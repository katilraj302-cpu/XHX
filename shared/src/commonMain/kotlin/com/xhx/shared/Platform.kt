package com.xhx.shared

/** Shared core entry points. Kept tiny so the iOS export surface is predictable. */
fun xhxVersion(): String = "1.0.0"

/** Human readable platform string, e.g. "iOS 17.2". */
expect fun platformName(): String
