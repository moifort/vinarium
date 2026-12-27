package com.polyforms.vinarium.shared.platform

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.core.net.toUri

fun Context.copyText(text: String) {
    getSystemService(ClipboardManager::class.java)?.setPrimaryClip(ClipData.newPlainText(null, text))
}

/** A mail already written, in the person's own mail app; without one, the apps that can send a text. */
fun Context.composeMail(subject: String, body: String) {
    val mail = Intent(Intent.ACTION_SENDTO, "mailto:?subject=${Uri.encode(subject)}&body=${Uri.encode(body)}".toUri()).putExtra(Intent.EXTRA_SUBJECT, subject).putExtra(Intent.EXTRA_TEXT, body)
    try {
        startActivity(mail)
    } catch (none: ActivityNotFoundException) {
        startActivity(Intent.createChooser(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_SUBJECT, subject).putExtra(Intent.EXTRA_TEXT, body), null))
    }
}
