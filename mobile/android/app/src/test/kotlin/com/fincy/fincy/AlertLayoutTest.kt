package com.fincy.fincy

import com.fincy.fincy.alerts.AlertLayout
import com.fincy.fincy.contract.AlertBatchMsg
import com.fincy.fincy.contract.PaymentAlertMsg
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class AlertLayoutTest {
    private fun batch(clearAt: Long = 10_000L) = AlertBatchMsg(
        alerts = listOf(
            PaymentAlertMsg(7, "Paid Asha", "Rs 250 at Cafe", "Split", "Change", 5_000L, "Food", "A", 0xFF0A7363, 25_000L, "Asha"),
            PaymentAlertMsg(9, "Paid Ravi", "Rs 90 at Shop", "Split", "Change", 6_000L, "", "₹", 0xFF4350BC, 9_000L, "Ravi"),
        ),
        groupKey = "payments",
        summaryTitle = "2 payments today",
        summaryLines = listOf("Asha Rs 250", "Ravi Rs 90"),
        publicText = "Payment recorded",
        channelName = "Payment alerts",
        clearAtMillis = clearAt,
        swipeAcceptHint = "Swipe to accept",
        swipeDismissHint = "Swipe to dismiss",
    )

    @Test
    fun childrenCarrySplitThenChangeWithTheirId() {
        val layout = AlertLayout.layout(batch(), 1_000L, false)
        val first = layout.children[0]
        assertEquals(7, first.id)
        assertEquals(listOf("split", "change"), first.actions.map { it.action })
        assertEquals(listOf("Split", "Change"), first.actions.map { it.label })
        assertEquals(9, layout.children[1].id)
        assertEquals(7L, first.txnId)
    }

    @Test
    fun childrenCarryTheAmountAndPayeeForThePopupHeader() {
        val layout = AlertLayout.layout(batch(), 1_000L, false)
        assertEquals(25_000L, layout.children[0].amountPaise)
        assertEquals("Asha", layout.children[0].payee)
        assertEquals(0L, layout.summary.amountPaise)
        assertEquals("", layout.summary.payee)
    }

    @Test
    fun anAcceptComesFirstWithItsCategory() {
        val withYes = PaymentAlertMsg(7, "t", "b", "Split", "Change", 5_000L, "Food", "A", 0xFF0A7363, 25_000L, "Asha", "Yes, Food", "food")
        val layout = AlertLayout.layout(batch().copy(alerts = listOf(withYes)), 1_000L, false)
        val actions = layout.children.single().actions
        assertEquals(listOf("accept", "split", "change"), actions.map { it.action })
        assertEquals(listOf("Yes, Food", "Split", "Change"), actions.map { it.label })
        assertEquals("food", actions[0].category)
        assertEquals(null, actions[1].category)
    }

    private fun withYes(): AlertBatchMsg {
        val yes = PaymentAlertMsg(7, "t", "b", "Split", "Change", 5_000L, "Food", "A", 0xFF0A7363, 25_000L, "Asha", "Yes, Food", "food")
        return batch().copy(alerts = listOf(yes))
    }

    @Test
    fun onFourteenAChildHasSplitAndChangeAndASwipeAccept() {
        val child = AlertLayout.layout(withYes(), 1_000L, true).children.single()
        assertEquals(listOf("split", "change"), child.actions.map { it.action })
        assertEquals("food", child.dismissAccept)
        assertEquals(10_000L, child.clearAtMillis)
    }

    @Test
    fun onFourteenNoSuggestionMeansNoSwipeAccept() {
        val child = AlertLayout.layout(batch(), 1_000L, true).children[0]
        assertEquals(null, child.dismissAccept)
        assertEquals(listOf("split", "change"), child.actions.map { it.action })
    }

    @Test
    fun onFourteenTheHintSaysAcceptWithASuggestionElseDismiss() {
        assertEquals("Swipe to accept", AlertLayout.layout(withYes(), 1_000L, true).children.single().hint)
        assertEquals("Swipe to dismiss", AlertLayout.layout(batch(), 1_000L, true).children[0].hint)
    }

    @Test
    fun belowFourteenAndTheSummaryHaveNoHint() {
        assertEquals("", AlertLayout.layout(withYes(), 1_000L, false).children.single().hint)
        assertEquals("", AlertLayout.layout(batch(), 1_000L, false).children[0].hint)
        assertEquals("", AlertLayout.layout(batch(), 1_000L, true).summary.hint)
        assertEquals("", AlertLayout.layout(batch(), 1_000L, false).summary.hint)
    }

    @Test
    fun belowFourteenKeepsYesFirstAndNoSwipe() {
        val child = AlertLayout.layout(withYes(), 1_000L, false).children.single()
        assertEquals(listOf("accept", "split", "change"), child.actions.map { it.action })
        assertEquals(null, child.dismissAccept)
    }

    @Test
    fun theSummaryNeverCarriesASwipeAccept() {
        for (swipe in listOf(true, false)) {
            val summary = AlertLayout.layout(withYes(), 1_000L, swipe).summary
            assertEquals(null, summary.dismissAccept)
            assertTrue(summary.actions.isEmpty())
        }
    }

    @Test
    fun childrenCarryLookFields() {
        val layout = AlertLayout.layout(batch(), 1_000L, false)
        val first = layout.children[0]
        assertEquals(5_000L, first.whenMillis)
        assertEquals("Food", first.subText)
        assertEquals("A", first.badgeLetter)
        assertEquals(0xFF0A7363.toInt(), first.badgeArgb)
        assertEquals("", layout.children[1].subText)
        assertEquals("₹", layout.children[1].badgeLetter)
    }

    @Test
    fun summaryPostsOnlyWithAChild() {
        assertFalse(AlertLayout.shouldPostSummary(0, 0))
        assertTrue(AlertLayout.shouldPostSummary(1, 0))
        assertTrue(AlertLayout.shouldPostSummary(0, 2))
    }

    @Test
    fun summaryIsGroupSummaryWithAllLines() {
        val s = AlertLayout.layout(batch(), 1_000L, false).summary
        assertEquals(-1, s.id)
        assertTrue(s.isGroupSummary)
        assertEquals(listOf("Asha Rs 250", "Ravi Rs 90"), s.lines)
        assertEquals("2 payments today", s.title)
        assertEquals("payments", s.group)
    }

    @Test
    fun timeoutIsClearAtMinusNowNeverNegative() {
        assertEquals(9_000L, AlertLayout.layout(batch(10_000L), 1_000L, false).children[0].timeoutAfterMs)
        assertEquals(0L, AlertLayout.layout(batch(500L), 1_000L, false).children[0].timeoutAfterMs)
        assertEquals(9_000L, AlertLayout.layout(batch(10_000L), 1_000L, false).summary.timeoutAfterMs)
    }

    @Test
    fun publicVersionHasNoAmount() {
        val layout = AlertLayout.layout(batch(), 1_000L, false)
        for (c in layout.children + layout.summary) {
            assertEquals("Payment recorded", c.publicTitle)
            assertFalse(c.publicTitle.contains("Rs"))
        }
    }

    @Test
    fun ongoingAndNoAutoCancel() {
        val layout = AlertLayout.layout(batch(), 1_000L, false)
        for (c in layout.children) {
            assertTrue(c.ongoing)
            assertFalse(c.autoCancel)
            assertTrue(c.onlyAlertOnce)
            assertTrue(c.visibilityPrivate)
            assertEquals("payments", c.group)
        }
    }

    @Test
    fun aBatchWithNoNewChildStillPostsItsSummary() {
        val none = batch().let {
            it.copy(alerts = emptyList(), summaryTitle = "1 payment today", summaryLines = listOf("Asha Rs 250"))
        }
        val layout = AlertLayout.layout(none, 1_000L, false)
        assertTrue(layout.children.isEmpty())
        assertTrue(AlertLayout.shouldPost(layout))
        assertEquals("1 payment today", layout.summary.title)
    }

    @Test
    fun aBatchPastItsClearTimeIsNotPosted() {
        assertFalse(AlertLayout.shouldPost(AlertLayout.layout(batch(500L), 1_000L, false)))
    }
}
