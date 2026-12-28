package com.polyforms.vinarium.features

import com.polyforms.vinarium.shared.bottle.ArtworkFiles
import java.io.File

/** The files the app reads from its assets, read from the project: a unit test has no Android. */
object ProjectArtwork {
    private val folders = listOf("BeverageArtwork", "Glassware", "Landscapes").map { File("../../ios/Vinarium/Resources/$it") }

    fun install() {
        ArtworkFiles.open = { name -> folders.map { File(it, name) }.first(File::exists).inputStream() }
    }
}
