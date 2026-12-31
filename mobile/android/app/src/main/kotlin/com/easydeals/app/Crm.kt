package com.easydeals.app

import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL

/** Small helpers to talk to the CRM database. */
object Crm {
    fun last10(s: String?): String {
        val d = (s ?: "").filter { it in '0'..'9' }
        return if (d.length > 10) d.takeLast(10) else d
    }

    fun http(method: String, url: String, body: String?, key: String, token: String? = null, prefer: String? = null, connectMs: Int = 15000, readMs: Int = 30000): String {
        val c = URL(url).openConnection() as HttpURLConnection
        try {
            c.requestMethod = method
            c.connectTimeout = connectMs
            c.readTimeout = readMs
            c.setRequestProperty("apikey", key)
            if (token != null) c.setRequestProperty("Authorization", "Bearer $token")
            if (prefer != null) c.setRequestProperty("Prefer", prefer)
            if (body != null) {
                c.doOutput = true
                c.setRequestProperty("Content-Type", "application/json")
                c.outputStream.use { it.write(body.toByteArray()) }
            }
            val code = c.responseCode
            val text = (if (code < 400) c.inputStream else c.errorStream)?.use { it.readBytes().toString(Charsets.UTF_8) } ?: ""
            if (code >= 400) throw IOException("$code $text")
            return text
        } finally {
            c.disconnect()
        }
    }
}
