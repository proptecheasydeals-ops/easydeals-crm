package com.easydeals.app

import android.content.Context
import android.provider.CallLog
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone

/**
 * Phone call log -> CRM table device_calls.
 * Only calls whose number belongs to a CRM lead of this person are sent. All other calls stay on the phone.
 */
object CallSync {
    private var byPhone = HashMap<String, MutableList<Long>>()
    private var leadsAt = 0L
    private var leadsOf = ""

    @Synchronized
    fun run(ctx: Context, token: String, uid: String, url: String, key: String) {
        try {
            registerPhone(ctx, token, uid, url, key)
        } catch (_: Exception) {
            // Only the caller name needs this key: the call log is still sent, and the key is asked for again next time.
        }
        val now = System.currentTimeMillis()
        if (byPhone.isEmpty() || leadsOf != uid || now - leadsAt > 600_000) loadLeads(token, uid, url, key)

        val sp = ctx.getSharedPreferences("sync", 0)
        val stored = sp.getLong("since_$uid", 0)
        // First time: the last 30 days. Later: from the last call, with 6 hours of overlap (the database skips repeats).
        val since = if (stored == 0L) now - 30L * 86_400_000 else stored - 6L * 3_600_000
        val iso = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'", Locale.US).apply { timeZone = TimeZone.getTimeZone("UTC") }
        val rows = ArrayList<JSONObject>()
        var newest = stored
        ctx.contentResolver.query(
            CallLog.Calls.CONTENT_URI,
            arrayOf(CallLog.Calls.NUMBER, CallLog.Calls.TYPE, CallLog.Calls.DURATION, CallLog.Calls.DATE),
            "${CallLog.Calls.DATE}>?", arrayOf(since.toString()), "${CallLog.Calls.DATE} ASC"
        )?.use { c ->
            while (c.moveToNext()) {
                val date = c.getLong(3)
                if (date > newest) newest = date
                val num = Crm.last10(c.getString(0))
                if (num.length < 10) continue
                val leads = byPhone[num] ?: continue // not a CRM lead: never sent
                val dir = when (c.getInt(1)) {
                    CallLog.Calls.INCOMING_TYPE, CallLog.Calls.ANSWERED_EXTERNALLY_TYPE -> "in"
                    CallLog.Calls.OUTGOING_TYPE -> "out"
                    CallLog.Calls.MISSED_TYPE -> "missed"
                    CallLog.Calls.REJECTED_TYPE -> "rejected"
                    else -> continue
                }
                for (id in leads) rows.add(
                    JSONObject().put("lead_id", id).put("by_id", uid).put("phone", num).put("direction", dir)
                        .put("duration_sec", c.getLong(2)).put("started_at", iso.format(Date(date)))
                )
            }
        }
        for (part in rows.chunked(200)) {
            Crm.http("POST", "$url/rest/v1/device_calls?on_conflict=by_id,started_at,lead_id", JSONArray(part).toString(), key, token, "resolution=ignore-duplicates,return=minimal")
        }
        if (newest > stored) sp.edit().putLong("since_$uid", newest).apply()
    }

    private fun loadLeads(token: String, uid: String, url: String, key: String) {
        val m = HashMap<String, MutableList<Long>>()
        var off = 0
        while (true) {
            val a = JSONArray(Crm.http("GET", "$url/rest/v1/leads?select=id,phone&order=id&limit=1000&offset=$off", null, key, token))
            for (i in 0 until a.length()) {
                val o = a.getJSONObject(i)
                val p = Crm.last10(o.optString("phone"))
                if (p.length == 10) m.getOrPut(p) { ArrayList() }.add(o.getLong("id"))
            }
            if (a.length() < 1000) break
            off += 1000
        }
        byPhone = m
        leadsOf = uid
        leadsAt = System.currentTimeMillis()
    }

    /** One secret key per phone and person, used by CallReceiver to ask who is calling. */
    private fun registerPhone(ctx: Context, token: String, uid: String, url: String, key: String) {
        val sp = ctx.getSharedPreferences("cid", 0)
        if (sp.getString("key", "")!!.isNotEmpty() && sp.getString("uid", "") == uid) return
        val k = Crm.http("POST", "$url/rest/v1/rpc/register_device", "{}", key, token).trim().trim('"')
        if (k.length >= 32) sp.edit().putString("key", k).putString("uid", uid).putString("url", url).putString("api", key).apply()
    }

    fun logout(ctx: Context) {
        ctx.getSharedPreferences("cid", 0).edit().clear().apply()
        byPhone = HashMap()
        leadsOf = ""
    }
}
