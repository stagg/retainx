// Copyright (C) 2026 Josh Stagg
// SPDX-License-Identifier: MIT
package me.stagg.retainx

import androidx.compose.runtime.AbstractApplier
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Composition
import androidx.compose.runtime.Recomposer
import androidx.compose.runtime.retain.LocalRetainedValuesStoreProvider
import androidx.compose.runtime.retain.ManagedRetainedValuesStore
import kotlin.coroutines.EmptyCoroutineContext
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertSame

/**
 * Abandoned compositions. Drives a bare [Composition] since a UI test host can't recover from a
 * composition that throws.
 */
class RetainAbandonTest : BaseComposeTest() {
  private val recomposer = Recomposer(EmptyCoroutineContext)
  private val store = ManagedRetainedValuesStore()

  @Test
  fun restoredValueGoesBackToStoreWhenAbandoned() {
    lateinit var original: Tracker
    compose { original = retain(key = "tracker") { Tracker() } }.dispose()

    lateinit var restored: Tracker
    assertFailsWith<AbandonException> {
      compose {
        restored = retain(key = "tracker") { Tracker() }
        throw AbandonException()
      }
    }
    assertSame(original, restored)
    // Already retained, so it's neither unused nor retired: the store still holds it
    assertEquals(Counts(retained = 1, entered = 1, exited = 1), original.counts)

    lateinit var next: Tracker
    val composition = compose { next = retain(key = "tracker") { Tracker() } }
    assertSame(original, next)
    assertEquals(Counts(retained = 1, entered = 2, exited = 1), original.counts)

    composition.dispose()
    store.dispose()
    assertEquals(Counts(retained = 1, entered = 2, exited = 2, retired = 1), original.counts)
  }

  @Test
  fun newValueIsUnusedWhenAbandoned() {
    lateinit var value: Tracker
    assertFailsWith<AbandonException> {
      compose {
        value = retain(key = "tracker") { Tracker() }
        throw AbandonException()
      }
    }
    assertEquals(Counts(unused = 1), value.counts)
    store.dispose()
    assertEquals(Counts(unused = 1), value.counts)
  }

  private fun compose(content: @Composable () -> Unit): Composition =
    Composition(UnitApplier, recomposer).apply {
      setContent { LocalRetainedValuesStoreProvider(store, content) }
    }

  private class AbandonException : RuntimeException()

  private object UnitApplier : AbstractApplier<Unit>(Unit) {
    override fun insertTopDown(index: Int, instance: Unit) = Unit

    override fun insertBottomUp(index: Int, instance: Unit) = Unit

    override fun remove(index: Int, count: Int) = Unit

    override fun move(from: Int, to: Int, count: Int) = Unit

    override fun onClear() = Unit
  }
}
