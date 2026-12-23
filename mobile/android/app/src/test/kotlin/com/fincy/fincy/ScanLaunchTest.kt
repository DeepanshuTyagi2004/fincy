package com.fincy.fincy

import com.fincy.fincy.scan.LaunchRouteStore
import com.fincy.fincy.scan.ScanLaunch
import com.fincy.fincy.scan.ScanWidgetLaunch
import com.fincy.fincy.scan.TileLaunch
import com.fincy.fincy.scan.UpiAppInfo
import com.fincy.fincy.scan.UpiHandoff
import com.fincy.fincy.scan.UpiLauncher
import com.fincy.fincy.scan.UpiResolution
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import android.app.PendingIntent
import android.content.Intent
import org.junit.Assert.assertTrue
import org.junit.Test

class ScanLaunchTest {
    // Owner's phone (Android 16, 12 UPI apps, no default): resolveActivity
    // returned null, which read as "no UPI app". The list decides now.
    @Test
    fun `many UPI apps and no default open the chooser`() {
        assertEquals(UpiResolution.SYSTEM_RESOLVER, UpiResolution.of(12, null))
        assertEquals(UpiResolution.SYSTEM_RESOLVER, UpiResolution.of(12, "android"))
    }

    @Test
    fun `a default app or a single app opens directly`() {
        assertEquals(UpiResolution.APP, UpiResolution.of(12, "com.google.android.apps.nbu.paisa.user"))
        assertEquals(UpiResolution.APP, UpiResolution.of(1, null))
    }

    @Test
    fun `no UPI app is none`() {
        assertEquals(UpiResolution.NONE, UpiResolution.of(0, null))
        assertEquals(UpiResolution.NONE, UpiResolution.of(0, "android"))
    }

    private class FakeLauncher(private val resolution: UpiResolution, private val startResult: Boolean = true) : UpiLauncher {
        val started = mutableListOf<Pair<String, Boolean>>()
        val startedIn = mutableListOf<Pair<String, String>>()
        var installed = setOf<String>()
        var listed = emptyList<UpiAppInfo>()
        override fun resolve(uri: String) = resolution
        override fun startIn(uri: String, packageName: String): Boolean {
            if (packageName !in installed) return false
            startedIn += uri to packageName
            return true
        }
        override fun apps() = listed
        override fun start(uri: String, chooser: Boolean): Boolean {
            started += uri to chooser
            return startResult
        }
    }

    private val uri = "upi://pay?pa=shop@okbank&pn=Shop%20One&am=10.00&tn=a%20b"

    @Test
    fun `an app with a default handler gets the uri unchanged and no chooser`() {
        val l = FakeLauncher(UpiResolution.APP)
        assertTrue(UpiHandoff(l).open(uri))
        assertEquals(listOf(uri to false), l.started)
    }

    @Test
    fun `no default handler uses the chooser`() {
        val l = FakeLauncher(UpiResolution.SYSTEM_RESOLVER)
        assertTrue(UpiHandoff(l).open(uri))
        assertEquals(listOf(uri to true), l.started)
    }

    @Test
    fun `no UPI app starts nothing and reports false`() {
        val l = FakeLauncher(UpiResolution.NONE)
        assertFalse(UpiHandoff(l).open(uri))
        assertTrue(l.started.isEmpty())
    }

    @Test
    fun `the shortcut uri and the tile or widget extra mean scan`() {
        assertEquals("/scan", ScanLaunch.routeFor("fincy://scan", false))
        assertEquals("/scan", ScanLaunch.routeFor(null, true))
        assertNull(ScanLaunch.routeFor(null, false))
        assertNull(ScanLaunch.routeFor("fincy://other", false))
    }

    @Test
    fun `the store keeps a pending scan across a plain launch and hands it out once`() {
        val s = LaunchRouteStore()
        assertNull(s.consume())
        s.capture(null, true)
        s.capture(null, false)
        assertEquals("/scan", s.consume())
        assertNull(s.consume())
    }

    @Test
    fun `a refused start reports false`() {
        assertFalse(UpiHandoff(FakeLauncher(UpiResolution.APP, startResult = false)).open(uri))
    }

    @Test
    fun `only the upi scheme is handed over, in any case`() {
        for (bad in listOf("https://x", "file:///x", "content://x", "tel:1", "", "pay?pa=a@b", ":x", "upix://pay")) {
            val l = FakeLauncher(UpiResolution.APP)
            assertFalse(bad, UpiHandoff(l).open(bad))
            assertTrue(bad, l.started.isEmpty())
        }
        val l = FakeLauncher(UpiResolution.APP)
        assertTrue(UpiHandoff(l).open("UPI://pay?pa=a@b"))
        assertEquals(listOf("UPI://pay?pa=a@b" to false), l.started)
    }

    @Test
    fun `a chosen package gets the uri unchanged through setPackage, never the chooser`() {
        val l = FakeLauncher(UpiResolution.SYSTEM_RESOLVER).apply { installed = setOf("com.a") }
        assertTrue(UpiHandoff(l).open(uri, "com.a"))
        assertEquals(listOf(uri to "com.a"), l.startedIn)
        assertTrue(l.started.isEmpty())
    }

    @Test
    fun `a chosen package that is gone reports false and does not fall back to the chooser`() {
        val l = FakeLauncher(UpiResolution.APP)
        assertFalse(UpiHandoff(l).open(uri, "com.gone"))
        assertTrue(l.started.isEmpty())
    }

    @Test
    fun `no package or a blank one keeps the chooser logic`() {
        val l = FakeLauncher(UpiResolution.SYSTEM_RESOLVER)
        assertTrue(UpiHandoff(l).open(uri, null))
        assertTrue(UpiHandoff(l).open(uri, " "))
        assertEquals(listOf(uri to true, uri to true), l.started)
    }

    @Test
    fun `a chosen package still needs a upi uri`() {
        val l = FakeLauncher(UpiResolution.APP).apply { installed = setOf("com.a") }
        assertFalse(UpiHandoff(l).open("https://x", "com.a"))
        assertTrue(l.startedIn.isEmpty())
    }

    @Test
    fun `apps are distinct by package and sorted by label ignoring case`() {
        val l = FakeLauncher(UpiResolution.APP).apply {
            listed = listOf(
                UpiAppInfo("p.z", "Zeta", byteArrayOf()),
                UpiAppInfo("p.b", "bhim", byteArrayOf()),
                UpiAppInfo("p.z", "Zeta again", byteArrayOf()),
                UpiAppInfo("p.a", "Alpha", byteArrayOf()),
            )
        }
        assertEquals(listOf("Alpha", "bhim", "Zeta"), UpiHandoff(l).apps().map { it.label })
    }

    @Test
    fun `a recreated activity does not capture the launch`() {
        assertTrue(ScanLaunch.captureOnCreate(null))
        assertFalse(ScanLaunch.captureOnCreate(Any()))
    }

    @Test
    fun `the tile starts MainActivity with the scan extra, by PendingIntent from API 34`() {
        val old = TileLaunch.forSdk(33)
        assertEquals("com.fincy.fincy.MainActivity", old.componentClass)
        assertEquals(ScanLaunch.EXTRA, old.extra)
        assertFalse(old.usePendingIntent)
        assertTrue(TileLaunch.forSdk(34).usePendingIntent)
        assertTrue(TileLaunch.forSdk(35).usePendingIntent)
    }

    @Test
    fun `the widget starts MainActivity with the scan extra through an immutable PendingIntent`() {
        val w = ScanWidgetLaunch.create()
        assertEquals("com.fincy.fincy.MainActivity", w.componentClass)
        assertEquals(ScanLaunch.EXTRA, w.extra)
        assertEquals(Intent.FLAG_ACTIVITY_NEW_TASK, w.intentFlags)
        assertEquals(PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT, w.pendingFlags)
        assertTrue(w.pendingFlags and PendingIntent.FLAG_IMMUTABLE != 0)
        assertEquals("/scan", ScanLaunch.routeFor(null, true))
    }

    @Test
    fun routeExtraAcceptsOnlyAPaymentDetailPath() {
        val s = LaunchRouteStore()
        s.capture(null, false, "/txn/42")
        assertEquals("/txn/42", s.consume())
        s.capture(null, false, "/settings")
        assertNull(s.consume())
        s.capture(null, false, "/txn/42/../x")
        assertNull(s.consume())
    }

    @Test
    fun `the balance-check notice opens its page, by that exact route only`() {
        val s = LaunchRouteStore()
        s.capture(null, false, "/balance-checks")
        assertEquals("/balance-checks", s.consume())
        for (bad in listOf("/balance-checks/x", "/balance-checks?a=1", "/balance-checks\n", "x/balance-checks")) {
            s.capture(null, false, bad)
            assertNull(bad, s.consume())
        }
    }
}
