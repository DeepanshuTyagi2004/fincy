package com.fincy.fincy.popup

/**
 * Makes sure an engine is destroyed exactly once. A FlutterFragmentActivity's fragment destroys
 * an engine handed over through `provideFlutterEngine` itself (new-engine arguments default to
 * `destroyEngineWithFragment = true`), so the activity may only destroy it when that has not
 * happened. [markDestroyed] is called from the engine's `onEngineWillDestroy`.
 */
class DestroyOnce {
    private var done = false

    fun markDestroyed() {
        done = true
    }

    fun destroyUnlessDone(destroy: () -> Unit) {
        if (done) return
        done = true
        destroy()
    }
}
