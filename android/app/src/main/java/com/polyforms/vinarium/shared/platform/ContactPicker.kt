package com.polyforms.vinarium.shared.platform

import android.content.ContentResolver
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.provider.ContactsContract
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.coerceAtLeast
import androidx.core.graphics.scale
import java.io.ByteArrayOutputStream
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** A contact the reader picked: the name copied to the book, and their portrait, small, which stays on this phone. */
class PickedContact(val name: String, val portrait: ByteArray?)

/** Opens the phone's contact picker; hands back the chosen contact, nothing else of the address book. */
@Composable
fun rememberContactPicker(onPick: (PickedContact) -> Unit): () -> Unit {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val launcher = rememberLauncherForActivityResult(ActivityResultContracts.PickContact()) { uri ->
        if (uri == null) return@rememberLauncherForActivityResult
        val resolver = context.contentResolver
        scope.launch { withContext(Dispatchers.IO) { resolver.contact(uri) }?.let(onPick) }
    }
    return { launcher.launch(null) }
}

private fun ContentResolver.contact(uri: Uri): PickedContact? = runCatching {
    val columns = arrayOf(ContactsContract.Contacts.DISPLAY_NAME)
    val name = query(uri, columns, null, null, null)?.use { if (it.moveToFirst()) it.getString(0) else null }?.trim()
    if (name.isNullOrEmpty()) null else PickedContact(name, portrait(uri))
}.getOrNull()

/** The contact's thumbnail. The app asks for no access to the address book: a phone that refuses the picture leaves the initials. */
private fun ContentResolver.portrait(uri: Uri): ByteArray? = runCatching {
    val photo = ContactsContract.Contacts.openContactPhotoInputStream(this, uri)?.use(BitmapFactory::decodeStream) ?: return@runCatching null
    val ratio = minOf(1f, 180f / maxOf(photo.width, photo.height))
    val small = photo.scale((photo.width * ratio).toInt().coerceAtLeast(1), (photo.height * ratio).toInt().coerceAtLeast(1))
    ByteArrayOutputStream().also { small.compress(Bitmap.CompressFormat.JPEG, 85, it) }.toByteArray()
}.getOrNull()
