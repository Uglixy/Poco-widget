plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}
android {
    namespace = "com.poco.schedulewidget"
    compileSdk = 35
    defaultConfig {
        applicationId = "com.poco.schedulewidget"
        minSdk = 26
        targetSdk = 35
        versionCode = 3
        versionName = "2.1"
    }
    // Постоянный ключ: новые сборки ставятся поверх старых, данные не теряются.
    signingConfigs {
        getByName("debug") { storeFile = file("debug.keystore") }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
    testOptions { unitTests.isIncludeAndroidResources = true }
}
dependencies {
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.robolectric:robolectric:4.14.1")
}
