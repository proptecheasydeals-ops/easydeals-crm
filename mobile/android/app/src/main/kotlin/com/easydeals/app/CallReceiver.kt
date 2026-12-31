package com.easydeals.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.telephony.TelephonyManager
import org.json.JSONObject
import kotlin.concurrent.thread

/**
 * Incoming call: asks the CRM whose number it is (owner whose deal is closed, buyer, owner lead or a new number)
 * and shows it as a notification above the call. Only the caller's number is sent, and only to our own CRM.
 */
class CallReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, i: Intent) {
        if (i.action != TelephonyManager.ACTION_PHONE_STATE_CHANGED) return
        val sp = ctx.getSharedPreferences("cid", 0)
        val key = sp.getString("key", "")!!
        if (key.isEmpty()) return // nobody is logged in on this phone
        val now = System.currentTimeMillis()
        when (i.getStringExtra(TelephonyManager.EXTRA_STATE)) {
            TelephonyManager.EXTRA_STATE_RINGING -> {
                @Suppress("DEPRECATION")
                val n = Crm.last10(i.getStringExtra(TelephonyManager.EXTRA_INCOMING_NUMBER))
                if (n.length < 10) return // the second broadcast brings the number
                if (n == sp.getString("num", "") && now - sp.getLong("t", 0) < 30_000 && sp.getString("st", "") == "ring") return
                sp.edit().putString("num", n).putLong("t", now).putString("st", "ring").putString("bucket", "").putString("title", "").apply()
                work {
                    val r = JSONObject(rpc(ctx, "caller_id", n, key))
                    val bucket = r.optString("bucket", "unknown")
                    val items = r.optJSONArray("items")
                    var title = "Naya number"
                    var detail = "CRM mein nahi hai. Call ke baad lead add karo."
                    if (items != null && items.length() > 0) {
                        title = items.getJSONObject(0).optString("title", title)
                        detail = items.getJSONObject(0).optString("detail", "")
                        if (items.length() > 1) detail += "\n+${items.length() - 1} aur record (CRM mein dekho)"
                    }
                    sp.edit().putString("bucket", bucket).putString("title", title).apply()
                    show(ctx, bucket, title, detail, n, false)
                }
            }
            TelephonyManager.EXTRA_STATE_OFFHOOK -> if (sp.getString("st", "") == "ring") sp.edit().putString("st", "talk").apply()
            TelephonyManager.EXTRA_STATE_IDLE -> {
                val st = sp.getString("st", "")
                val n = sp.getString("num", "")!!
                sp.edit().putString("st", "idle").apply()
                if (st != "ring" || n.isEmpty() || now - sp.getLong("t", 0) > 600_000) return
                // It rang and nobody answered: a missed call.
                val bucket = sp.getString("bucket", "")!!
                val title = sp.getString("title", "")!!
                if (bucket == "paid_owner" || bucket == "buyer") {
                    show(ctx, bucket, "Missed call: " + title.replaceFirst(Regex("^[^\\p{L}\\p{N}]+"), ""), "Wapas call karne ke liye yahan dabao. $n", n, true)
                }
                work { rpc(ctx, "call_missed", n, key) }
            }
        }
    }

    private fun work(f: () -> Unit) {
        val pr = goAsync()
        thread {
            try {
                f()
            } catch (_: Exception) {
                // no internet: stay silent
            } finally {
                pr.finish()
            }
        }
    }

    private fun rpc(ctx: Context, fn: String, n: String, key: String): String {
        val sp = ctx.getSharedPreferences("cid", 0)
        return Crm.http("POST", "${sp.getString("url", "")}/rest/v1/rpc/$fn", JSONObject().put("n", n).put("k", key).toString(), sp.getString("api", "")!!, connectMs = 5000, readMs = 4000)
    }

    private fun show(ctx: Context, bucket: String, title: String, detail: String, num: String, missed: Boolean) {
        val nm = ctx.getSystemService(NotificationManager::class.java) ?: return
        val vip = bucket == "paid_owner"
        nm.createNotificationChannel(NotificationChannel("calls_vip", "Deal closed owners", NotificationManager.IMPORTANCE_HIGH).apply { enableVibration(true) })
        nm.createNotificationChannel(NotificationChannel("calls", "Who is calling", NotificationManager.IMPORTANCE_HIGH))
        val open = if (missed) Intent(Intent.ACTION_DIAL, Uri.parse("tel:$num")).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        else Intent(ctx, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val pi = PendingIntent.getActivity(ctx, if (missed) 2 else 1, open, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val color = when (bucket) {
            "paid_owner" -> 0xFFD97706
            "buyer" -> 0xFF2563EB
            "owner_lead" -> 0xFF7C3AED
            else -> 0xFF6B7280
        }.toInt()
        val nb = Notification.Builder(ctx, if (vip) "calls_vip" else "calls")
            .setSmallIcon(if (missed) android.R.drawable.sym_call_missed else android.R.drawable.sym_call_incoming)
            .setContentTitle(title)
            .setContentText(detail.replace('\n', ' '))
            .setStyle(Notification.BigTextStyle().bigText(detail))
            .setColor(color)
            .setAutoCancel(true)
            .setContentIntent(pi)
            .setCategory(if (missed && Build.VERSION.SDK_INT >= 31) Notification.CATEGORY_MISSED_CALL else Notification.CATEGORY_MESSAGE)
        try {
            nm.notify(if (missed) 4101 else 4100, nb.build())
        } catch (_: SecurityException) {
            // notifications are not allowed on this phone
        }
    }
}
