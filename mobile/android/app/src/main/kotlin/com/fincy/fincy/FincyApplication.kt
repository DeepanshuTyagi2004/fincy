package com.fincy.fincy

import android.app.Application

/**
 * Process entry. Holds no state of its own: background reading starts through WorkManager
 * and the receiver, and [com.fincy.fincy.background.EngineHub] is a lazy singleton. It exists
 * so the manifest names an Application of ours rather than the Flutter default.
 */
class FincyApplication : Application()
