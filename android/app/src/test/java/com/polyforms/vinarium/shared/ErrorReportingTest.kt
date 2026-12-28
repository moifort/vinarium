package com.polyforms.vinarium.shared

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.EOFException
import java.io.IOException
import java.net.ConnectException
import java.net.SocketException
import java.net.SocketTimeoutException
import java.net.UnknownHostException

class ErrorReportingTest {
    @Test
    fun `a network lost is told apart, however deep it is wrapped`() {
        listOf(
            UnknownHostException(), ConnectException(), SocketTimeoutException(), EOFException(),
            SocketException("Software caused connection abort"),
        ).forEach { assertTrue("$it", isConnectivityLoss(RuntimeException(IOException(it)))) }
    }

    @Test
    fun `a server's refusal is not a lost network`() {
        assertFalse(isConnectivityLoss(ApiError.GraphQL(listOf("Refus"))))
    }
}
