plugins { kotlin("multiplatform") }

kotlin {
    jvm()
    listOf(iosArm64(), iosSimulatorArm64()).forEach {
        it.binaries.framework { baseName = "Shared"; isStatic = true }
    }
    sourceSets {
        commonMain.dependencies { }
        jvmTest.dependencies { implementation(kotlin("test")) }
    }
}
