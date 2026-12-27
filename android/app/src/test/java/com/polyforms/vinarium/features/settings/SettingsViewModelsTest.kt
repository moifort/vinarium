package com.polyforms.vinarium.features.settings

import com.polyforms.vinarium.features.cellar.CellarClientStub
import com.polyforms.vinarium.features.cellar.CellarSummary
import com.polyforms.vinarium.features.onboarding.CellarPreset
import com.polyforms.vinarium.features.onboarding.PresetChoice
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.joinAll
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.Instant
import java.time.ZoneOffset
import java.time.format.FormatStyle

class SettingsViewModelsTest {
    private val garage = CellarSummary("c2", "Garage", isPrimary = false, rows = 6, cols = 8, capacity = 48, placedCount = 31)

    private class Cellars(var list: () -> List<CellarSummary> = { emptyList() }) : CellarClientStub() {
        val calls = mutableListOf<String>()
        var refusal: Exception? = null
        var gate: CompletableDeferred<Unit>? = null
        override suspend fun cellars() = list()
        override suspend fun rename(id: String, name: String): CellarSummary {
            calls += "rename $id $name"
            gate?.await()
            refusal?.let { throw it }
            return CellarSummary(id, name, isPrimary = false)
        }

        override suspend fun delete(id: String) {
            calls += "delete $id"
            gate?.await()
            refusal?.let { throw it }
        }
    }

    private class Server(
        var reconfigured: ReconfigureOutcome = ReconfigureOutcome.Blocked(0),
        var failure: Exception? = null,
    ) : SettingsClient {
        val calls = mutableListOf<String>()
        private fun <T> answer(call: String, value: T): T {
            calls += call
            failure?.let { throw it }
            return value
        }

        override suspend fun firstName() = answer("firstName", "Camille")
        override suspend fun sharing() = answer("sharing", SharingSummary("Camille", 2))
        override suspend fun changelog() = answer("changelog", emptyList<ChangelogVersion>())
        override suspend fun reconfigure(rows: Int, cols: Int, zones: Int, cellarId: String?) =
            answer("reconfigure $rows $cols $zones $cellarId", reconfigured)
        override suspend fun exportData() = answer("export", "{}")
        override suspend fun importData(payload: String) = answer("import $payload", 12)
        override suspend fun deleteAccount() = answer("delete", Unit)
    }

    @Test
    fun `one count that fails leaves the other, and what was known`() = runTest {
        val cellars = Cellars { listOf(garage) }
        val server = Server()
        val model = SettingsHomeViewModel(cellars, server)
        model.load()
        cellars.list = { error("panne") }
        model.load()
        assertEquals(1, model.cellars?.size)
        assertEquals(2, model.sharing?.sharedWithCount)
    }

    @Test
    fun `a name is saved once, trimmed, and only when it changed`() = runTest {
        val client = Cellars()
        val model = CellarSettingsViewModel(garage, client)
        assertFalse(model.rename())
        model.name = "   "
        assertFalse(model.rename())
        model.name = " Salon "
        assertTrue(model.rename())
        assertFalse(model.rename())
        assertEquals(listOf("rename c2 Salon"), client.calls)
        // The rest of the cellar is kept as it was.
        assertEquals(garage.copy(name = "Salon"), model.cellar)
    }

    @Test
    fun `a deleted cellar is never renamed on the way out`() = runTest {
        val client = Cellars()
        val model = CellarSettingsViewModel(garage, client)
        model.name = "Salon"
        assertTrue(model.delete())
        assertFalse(model.rename())
        assertEquals(listOf("delete c2"), client.calls)
    }

    @Test
    fun `two names typed in a row are saved in order`() = runTest {
        val client = Cellars().apply { gate = CompletableDeferred() }
        val model = CellarSettingsViewModel(garage, client)
        model.name = "Salon"
        val first = launch { model.rename() }
        runCurrent()
        model.name = "Bureau"
        val second = launch { model.rename() }
        runCurrent()
        assertEquals(listOf("rename c2 Salon"), client.calls)
        client.gate?.complete(Unit)
        joinAll(first, second)
        assertEquals("Bureau", model.cellar.name)
    }

    @Test
    fun `a deletion under way takes neither a second one nor a name, and lets go when called off`() = runTest {
        val client = Cellars().apply { gate = CompletableDeferred() }
        val model = CellarSettingsViewModel(garage, client)
        val deletion = launch { model.delete() }
        runCurrent()
        model.name = "Salon"
        assertFalse(model.delete())
        assertFalse(model.rename())
        assertEquals(listOf("delete c2"), client.calls)
        deletion.cancelAndJoin()
        assertFalse(model.isDeleting)
    }

    @Test
    fun `a refused deletion says why and keeps the cellar`() = runTest {
        val model = CellarSettingsViewModel(garage, Cellars().apply { refusal = IllegalStateException("pas vide") })
        assertFalse(model.delete())
        assertEquals("pas vide", model.error)
        assertFalse(model.isDeleted)
    }

    @Test
    fun `a resize starts from the cellar, and a cooler fills it`() = runTest {
        val info = CellarSettingsInfo(3, 4, 2, 12, 5)
        val server = Server(ReconfigureOutcome.Success(info))
        val model = CellarReconfigureViewModel(garage, server)
        model.select(PresetChoice.Custom)
        assertEquals(info, model.submit())
        // Saved: a second tap while the page leaves changes nothing.
        assertNull(model.submit())
        val cooler = CellarPreset("x", "Marque", "Modèle", 38, 2)
        val other = CellarReconfigureViewModel(garage, server)
        other.select(PresetChoice.Preset(cooler))
        other.submit()
        val grid = cooler.defaultGrid()
        assertEquals(listOf("reconfigure 6 8 1 c2", "reconfigure ${grid.rows} ${grid.cols} 2 c2"), server.calls)
    }

    @Test
    fun `a resize that would strand bottles counts them, without an error`() = runTest {
        val model = CellarReconfigureViewModel(garage, Server(ReconfigureOutcome.Blocked(3)))
        assertNull(model.submit())
        assertEquals(3, model.blockedCount)
        assertNull(model.error)
        assertFalse(model.isSubmitting)
    }

    @Test
    fun `the session ends once the server erased the account, never before`() = runTest {
        var signedOut = 0
        val server = Server(failure = IllegalStateException("panne"))
        val model = ProfileSettingsViewModel("Camille", { signedOut++ }, server)
        model.deleteAccount()
        assertEquals("panne", model.deleteError)
        assertEquals(0, signedOut)
        server.failure = null
        model.deleteAccount()
        assertNull(model.deleteError)
        assertEquals(1, signedOut)
    }

    @Test
    fun `an unreadable file never reaches the server`() = runTest {
        val server = Server()
        val model = ImportExportViewModel(server)
        model.import { byteArrayOf(0xC3.toByte(), 0x28) }
        assertEquals("Fichier illisible.", model.error)
        model.import { null }
        assertEquals("Fichier illisible.", model.error)
        assertEquals(emptyList<String>(), server.calls)
        model.import { "{}".encodeToByteArray() }
        assertNull(model.error)
        assertEquals(listOf("import {}"), server.calls)
    }

    @Test
    fun `an export that cannot be written says so`() = runTest {
        val model = ImportExportViewModel(Server())
        assertTrue(model.prepareExport())
        model.finishExport { error("disque plein") }
        assertEquals("disque plein", model.error)
        assertNull(model.status)
        var written = ""
        model.finishExport { written = it }
        assertEquals("{}", written)
        assertEquals("Export terminé.", model.status)
    }

    @Test
    fun `a version without a date has no date text`() {
        assertNull(ChangelogVersion("1.0", null, emptyList()).dateText(FormatStyle.LONG))
        val dated = ChangelogVersion("1.0", Instant.EPOCH, emptyList()).dateText(FormatStyle.LONG, ZoneOffset.UTC)
        assertTrue(dated.orEmpty().contains("1970"))
    }
}
