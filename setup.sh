#!/usr/bin/env bash
# ============================================================================
#  ScheduleWidget — виджет расписания уроков 4x2 для HyperOS (POCO X8 Pro)
#  Kotlin 2.0.21 · AGP 8.7.2 · Gradle 8.10.2 · minSdk 26 · target/compileSdk 35
#
#  Запуск:   bash setup.sh          — создать проект ./ScheduleWidget
#            bash setup.sh --git    — то же + git init и первый коммит
# ============================================================================
set -euo pipefail

ROOT="ScheduleWidget"

mkdir -p "$ROOT/.github/workflows"
mkdir -p "$ROOT/app/src/main/java/com/poco/schedulewidget"
mkdir -p "$ROOT/app/src/test/java/com/poco/schedulewidget"
mkdir -p "$ROOT/app/src/main/res/layout"
mkdir -p "$ROOT/app/src/main/res/drawable"
mkdir -p "$ROOT/app/src/main/res/xml"
mkdir -p "$ROOT/app/src/main/res/values"
mkdir -p "$ROOT/app/src/main/res/mipmap-anydpi-v26"

cd "$ROOT"

# ---------------------------------------------------------------------------
# 1. GitHub Actions: Java 17 temurin + Gradle 8.10.2 -> app-debug.apk
# ---------------------------------------------------------------------------
cat > .github/workflows/build.yml <<'EOF'
name: Build ScheduleWidget APK

on:
  push:
    branches: [ main, master ]
  pull_request:
  workflow_dispatch:

jobs:
  build:
    name: Assemble debug APK
    runs-on: ubuntu-latest
    steps:
      - name: Checkout
        uses: actions/checkout@v7

      - name: Set up Java 17 (Temurin)
        uses: actions/setup-java@v6
        with:
          distribution: temurin
          java-version: '17'

      - name: Set up Gradle 8.10.2
        uses: gradle/actions/setup-gradle@v6.5.0
        with:
          gradle-version: '8.10.2'

      - name: Run unit tests
        run: gradle testDebugUnitTest --no-daemon --stacktrace

      - name: Build debug APK
        run: gradle assembleDebug --no-daemon --stacktrace

      - name: Upload APK artifact
        uses: actions/upload-artifact@v7
        with:
          name: ScheduleWidget-APK
          path: app/build/outputs/apk/debug/app-debug.apk
          if-no-files-found: error
          retention-days: 30
EOF

# ---------------------------------------------------------------------------
# 2. Gradle-конфигурация
# ---------------------------------------------------------------------------
cat > settings.gradle.kts <<'EOF'
pluginManagement {
    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        mavenCentral()
    }
}

rootProject.name = "ScheduleWidget"
include(":app")
EOF

cat > build.gradle.kts <<'EOF'
plugins {
    id("com.android.application") version "8.7.2" apply false
    id("org.jetbrains.kotlin.android") version "2.0.21" apply false
}
EOF

cat > gradle.properties <<'EOF'
org.gradle.jvmargs=-Xmx3072m -Dfile.encoding=UTF-8
org.gradle.parallel=true
org.gradle.caching=true
android.useAndroidX=true
android.nonTransitiveRClass=true
kotlin.code.style=official
EOF

cat > app/build.gradle.kts <<'EOF'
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
        versionCode = 1
        versionName = "1.0"
    }

    buildTypes {
        debug {
            isMinifyEnabled = false
        }
        release {
            isMinifyEnabled = false
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions {
        jvmTarget = "17"
    }
}

dependencies {
    testImplementation("junit:junit:4.13.2")
}

// В приложении нет runtime-зависимостей; JUnit используется только для unit-тестов.
EOF

cat > app/proguard-rules.pro <<'EOF'
# Minify выключен для debug и release — правила не требуются.
EOF

cat > .gitignore <<'EOF'
.gradle/
build/
app/build/
local.properties
.idea/
*.iml
captures/
.externalNativeBuild/
.cxx/
.DS_Store
EOF

# ---------------------------------------------------------------------------
# 3. Manifest + описание виджета
# ---------------------------------------------------------------------------
cat > app/src/main/AndroidManifest.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android">

    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
    <uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM"/>
    <uses-permission android:name="android.permission.USE_EXACT_ALARM"/>
    <uses-permission android:name="android.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS"/>

    <queries>
        <package android:name="com.miui.securitycenter"/>
        <package android:name="com.android.settings"/>
    </queries>

    <application
        android:allowBackup="true"
        android:icon="@mipmap/ic_launcher"
        android:roundIcon="@mipmap/ic_launcher_round"
        android:label="@string/app_name"
        android:supportsRtl="true"
        android:theme="@style/AppTheme">

        <activity
            android:name=".MainActivity"
            android:exported="true"
            android:launchMode="singleTop"
            android:windowSoftInputMode="adjustResize">
            <intent-filter>
                <action android:name="android.intent.action.MAIN"/>
                <category android:name="android.intent.category.LAUNCHER"/>
            </intent-filter>
        </activity>

        <receiver
            android:name=".ScheduleWidgetProvider"
            android:exported="true"
            android:label="@string/widget_label">
            <intent-filter>
                <action android:name="android.appwidget.action.APPWIDGET_UPDATE"/>
                <action android:name="com.poco.schedulewidget.TICK"/>
                <action android:name="com.poco.schedulewidget.CYCLE_DAY"/>
                <action android:name="com.poco.schedulewidget.RESET_DAY"/>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON"/>
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
                <action android:name="android.intent.action.TIME_SET"/>
                <action android:name="android.intent.action.TIMEZONE_CHANGED"/>
            </intent-filter>
            <meta-data
                android:name="android.appwidget.provider"
                android:resource="@xml/schedule_widget_info"/>
        </receiver>
    </application>
</manifest>
EOF

cat > app/src/main/res/xml/schedule_widget_info.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<appwidget-provider xmlns:android="http://schemas.android.com/apk/res/android"
    android:minWidth="250dp"
    android:minHeight="110dp"
    android:targetCellWidth="4"
    android:targetCellHeight="2"
    android:updatePeriodMillis="1800000"
    android:initialLayout="@layout/widget_schedule"
    android:previewLayout="@layout/widget_schedule"
    android:previewImage="@drawable/widget_preview"
    android:resizeMode="horizontal|vertical"
    android:widgetCategory="home_screen"
    android:description="@string/widget_description"/>
EOF

# ---------------------------------------------------------------------------
# 4. Верстка виджета и фоны
# ---------------------------------------------------------------------------
cat > app/src/main/res/layout/widget_schedule.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:id="@+id/root"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:orientation="horizontal"
    android:baselineAligned="false"
    android:background="@drawable/widget_bg"
    android:padding="13dp">

    <!-- Левая колонка: статус, текущий урок, кольцо прогресса + следующий звонок -->
    <RelativeLayout
        android:layout_width="0dp"
        android:layout_height="match_parent"
        android:layout_weight="1">

        <TextView
            android:id="@+id/status"
            android:layout_width="match_parent"
            android:layout_height="wrap_content"
            android:layout_alignParentTop="true"
            android:text="ИДЁТ УРОК"
            android:textColor="#3D7BFF"
            android:textSize="10sp"
            android:textStyle="bold"
            android:letterSpacing="0.09"
            android:maxLines="1"
            android:ellipsize="end"
            android:includeFontPadding="false"/>

        <LinearLayout
            android:id="@+id/current_row"
            android:layout_width="match_parent"
            android:layout_height="wrap_content"
            android:layout_below="@id/status"
            android:layout_marginTop="3dp"
            android:orientation="horizontal"
            android:gravity="center_vertical">

            <TextView
                android:id="@+id/icon"
                android:layout_width="wrap_content"
                android:layout_height="wrap_content"
                android:text="❚❚"
                android:textColor="#3D7BFF"
                android:textSize="15sp"
                android:textStyle="bold"
                android:includeFontPadding="false"/>

            <TextView
                android:id="@+id/current"
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:layout_marginStart="7dp"
                android:text="Алгебра"
                android:textColor="#FFFFFF"
                android:textSize="19sp"
                android:textStyle="bold"
                android:maxLines="1"
                android:ellipsize="end"
                android:includeFontPadding="false"/>
        </LinearLayout>

        <LinearLayout
            android:id="@+id/bottom_row"
            android:layout_width="match_parent"
            android:layout_height="wrap_content"
            android:layout_alignParentBottom="true"
            android:orientation="horizontal"
            android:gravity="center_vertical">

            <ImageView
                android:id="@+id/ring"
                android:layout_width="44dp"
                android:layout_height="44dp"
                android:scaleType="fitCenter"
                android:src="@drawable/ring_placeholder"
                android:contentDescription="@string/ring_desc"/>

            <LinearLayout
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                android:layout_marginStart="10dp"
                android:orientation="vertical">

                <TextView
                    android:id="@+id/next_time"
                    android:layout_width="match_parent"
                    android:layout_height="wrap_content"
                    android:text="09:25 – 10:10"
                    android:textColor="#FFFFFF"
                    android:textSize="13sp"
                    android:textStyle="bold"
                    android:maxLines="1"
                    android:ellipsize="end"
                    android:includeFontPadding="false"/>

                <TextView
                    android:id="@+id/next_name"
                    android:layout_width="match_parent"
                    android:layout_height="wrap_content"
                    android:layout_marginTop="2dp"
                    android:text="Далее · Русский язык"
                    android:textColor="#9AA4BB"
                    android:textSize="11.5sp"
                    android:maxLines="1"
                    android:ellipsize="end"
                    android:includeFontPadding="false"/>
            </LinearLayout>
        </LinearLayout>
    </RelativeLayout>

    <!-- Правая колонка: день недели, нумерованный список, круглая кнопка -->
    <RelativeLayout
        android:layout_width="122dp"
        android:layout_height="match_parent"
        android:layout_marginStart="12dp">

        <TextView
            android:id="@+id/day"
            android:layout_width="wrap_content"
            android:layout_height="wrap_content"
            android:layout_alignParentTop="true"
            android:layout_alignParentEnd="true"
            android:text="ПН"
            android:textColor="#8B93A7"
            android:textSize="11sp"
            android:textStyle="bold"
            android:letterSpacing="0.12"
            android:includeFontPadding="false"/>

        <TextView
            android:id="@+id/btn_next_day"
            android:layout_width="34dp"
            android:layout_height="34dp"
            android:layout_alignParentBottom="true"
            android:layout_alignParentEnd="true"
            android:background="@drawable/btn_circle"
            android:gravity="center"
            android:text="↻"
            android:textColor="#C9D2E3"
            android:textSize="16sp"
            android:textStyle="bold"
            android:contentDescription="@string/btn_day_desc"/>

        <TextView
            android:id="@+id/lessons"
            android:layout_width="match_parent"
            android:layout_height="wrap_content"
            android:layout_below="@id/day"
            android:layout_above="@id/btn_next_day"
            android:layout_marginTop="5dp"
            android:layout_marginBottom="4dp"
            android:text="1. Алгебра\n2. Русский язык\n3. Литература\n4. Английский язык\n5. Физкультура"
            android:textColor="#C9D2E3"
            android:textSize="11sp"
            android:lineSpacingExtra="1.5dp"
            android:maxLines="8"
            android:ellipsize="end"
            android:includeFontPadding="false"/>
    </RelativeLayout>
</LinearLayout>
EOF

cat > app/src/main/res/drawable/widget_bg.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<ripple xmlns:android="http://schemas.android.com/apk/res/android"
    android:color="#333D7BFF">
    <item>
        <shape android:shape="rectangle">
            <solid android:color="#000000"/>
            <corners android:radius="26dp"/>
            <stroke android:width="1dp" android:color="#161B26"/>
        </shape>
    </item>
    <item android:id="@android:id/mask">
        <shape android:shape="rectangle">
            <solid android:color="#FFFFFF"/>
            <corners android:radius="26dp"/>
        </shape>
    </item>
</ripple>
EOF

cat > app/src/main/res/drawable/btn_circle.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<ripple xmlns:android="http://schemas.android.com/apk/res/android"
    android:color="#4D3D7BFF">
    <item>
        <shape android:shape="oval">
            <solid android:color="#232833"/>
            <stroke android:width="1dp" android:color="#323949"/>
        </shape>
    </item>
    <item android:id="@android:id/mask">
        <shape android:shape="oval">
            <solid android:color="#FFFFFF"/>
        </shape>
    </item>
</ripple>
EOF

cat > app/src/main/res/drawable/ring_placeholder.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="44dp"
    android:height="44dp"
    android:viewportWidth="44"
    android:viewportHeight="44">
    <path
        android:pathData="M22,4 a18,18 0 1 1 -0.01,0"
        android:strokeColor="#3D7BFF"
        android:strokeWidth="4.2"
        android:fillColor="#00000000"/>
    <path
        android:pathData="M14,23 l6,6 l11,-12"
        android:strokeColor="#FFFFFF"
        android:strokeWidth="3.6"
        android:strokeLineCap="round"
        android:strokeLineJoin="round"
        android:fillColor="#00000000"/>
</vector>
EOF

cat > app/src/main/res/drawable/widget_preview.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="250dp"
    android:height="110dp"
    android:viewportWidth="250"
    android:viewportHeight="110">
    <path
        android:pathData="M26,0 L224,0 A26,26 0 0 1 250,26 L250,84 A26,26 0 0 1 224,110 L26,110 A26,26 0 0 1 0,84 L0,26 A26,26 0 0 1 26,0 Z"
        android:fillColor="#000000"
        android:strokeColor="#1A1F2B"
        android:strokeWidth="1"/>
    <path android:pathData="M16,18h84v7h-84z" android:fillColor="#3D7BFF"/>
    <path android:pathData="M16,34h118v13h-118z" android:fillColor="#FFFFFF"/>
    <path
        android:pathData="M36,67 a15,15 0 1 1 -0.01,0"
        android:strokeColor="#3D7BFF"
        android:strokeWidth="5"
        android:fillColor="#00000000"/>
    <path
        android:pathData="M29,82 l5,5 l10,-11"
        android:strokeColor="#FFFFFF"
        android:strokeWidth="4"
        android:strokeLineCap="round"
        android:strokeLineJoin="round"
        android:fillColor="#00000000"/>
    <path android:pathData="M214,16h20v6h-20z" android:fillColor="#8B93A7"/>
    <path android:pathData="M150,32h84v5h-84z" android:fillColor="#C9D2E3" android:fillAlpha="0.85"/>
    <path android:pathData="M150,44h70v5h-70z" android:fillColor="#C9D2E3" android:fillAlpha="0.85"/>
    <path android:pathData="M150,56h78v5h-78z" android:fillColor="#C9D2E3" android:fillAlpha="0.85"/>
    <path android:pathData="M150,68h60v5h-60z" android:fillColor="#C9D2E3" android:fillAlpha="0.85"/>
    <path android:pathData="M222,80 a12,12 0 1 1 -0.01,0 z" android:fillColor="#232833"/>
</vector>
EOF

cat > app/src/main/res/drawable/scroll_thumb.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android"
    android:shape="rectangle">
    <solid android:color="#663D7BFF"/>
    <corners android:radius="4dp"/>
    <size android:width="4dp"/>
</shape>
EOF

cat > app/src/main/res/drawable/text_cursor.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android"
    android:shape="rectangle">
    <size android:width="2dp"/>
    <solid android:color="#3D7BFF"/>
</shape>
EOF

cat > app/src/main/res/drawable/dialog_bg.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android"
    android:shape="rectangle">
    <solid android:color="#12161F"/>
    <corners android:radius="22dp"/>
    <stroke android:width="1dp" android:color="#232B3D"/>
</shape>
EOF

cat > app/src/main/res/drawable/ic_launcher_foreground.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="108"
    android:viewportHeight="108">
    <path
        android:pathData="M54,30 a24,24 0 1 1 -0.01,0"
        android:strokeColor="#3D7BFF"
        android:strokeWidth="6.5"
        android:fillColor="#00000000"/>
    <path
        android:pathData="M43,55 L51,63 L66,45"
        android:strokeColor="#FFFFFF"
        android:strokeWidth="6.5"
        android:strokeLineCap="round"
        android:strokeLineJoin="round"
        android:fillColor="#00000000"/>
</vector>
EOF

cat > app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/icon_bg"/>
    <foreground android:drawable="@drawable/ic_launcher_foreground"/>
    <monochrome android:drawable="@drawable/ic_launcher_foreground"/>
</adaptive-icon>
EOF

cat > app/src/main/res/mipmap-anydpi-v26/ic_launcher_round.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/icon_bg"/>
    <foreground android:drawable="@drawable/ic_launcher_foreground"/>
    <monochrome android:drawable="@drawable/ic_launcher_foreground"/>
</adaptive-icon>
EOF

# ---------------------------------------------------------------------------
# 5. Ресурсы: строки, цвета, тёмная тема, экран настроек
# ---------------------------------------------------------------------------
cat > app/src/main/res/values/strings.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <string name="app_name">Расписание</string>
    <string name="widget_label">Расписание 4×2</string>
    <string name="widget_description">Текущий урок, прогресс до звонка и весь день на одном экране</string>
    <string name="ring_desc">Прогресс урока</string>
    <string name="btn_day_desc">Следующий день</string>
</resources>
EOF

cat > app/src/main/res/values/colors.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="bg">#000000</color>
    <color name="accent">#3D7BFF</color>
    <color name="icon_bg">#0B1020</color>
</resources>
EOF

cat > app/src/main/res/values/themes.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <style name="AppTheme" parent="android:Theme.Material.NoActionBar">
        <item name="android:windowBackground">@color/bg</item>
        <item name="android:colorPrimary">@color/bg</item>
        <item name="android:colorPrimaryDark">@color/bg</item>
        <item name="android:colorAccent">@color/accent</item>
        <item name="android:colorControlActivated">@color/accent</item>
        <item name="android:colorControlHighlight">#333D7BFF</item>
        <item name="android:colorEdgeEffect">@color/accent</item>
        <item name="android:statusBarColor">@color/bg</item>
        <item name="android:navigationBarColor">@color/bg</item>
        <item name="android:windowLightStatusBar">false</item>
        <item name="android:windowLightNavigationBar">false</item>
        <item name="android:textColorPrimary">#FFFFFFFF</item>
        <item name="android:textColorSecondary">#FF8B93A7</item>
        <item name="android:textColorHint">#FF4E5870</item>
        <item name="android:textColorHighlight">#4D3D7BFF</item>
        <item name="android:textCursorDrawable">@drawable/text_cursor</item>
        <item name="android:alertDialogTheme">@style/AppDialog</item>
        <item name="android:windowLayoutInDisplayCutoutMode">shortEdges</item>
        <item name="android:windowOptOutEdgeToEdgeEnforcement">true</item>
    </style>

    <style name="AppDialog" parent="android:Theme.Material.Dialog.Alert">
        <item name="android:colorAccent">@color/accent</item>
        <item name="android:windowBackground">@drawable/dialog_bg</item>
        <item name="android:textColorPrimary">#FFFFFFFF</item>
        <item name="android:textColor">#FFE7ECF5</item>
    </style>
</resources>
EOF

cat > app/src/main/res/layout/activity_main.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<ScrollView xmlns:android="http://schemas.android.com/apk/res/android"
    android:id="@+id/scroll"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:background="@color/bg"
    android:scrollbars="vertical"
    android:scrollbarThumbVertical="@drawable/scroll_thumb"
    android:scrollbarSize="4dp"
    android:fadeScrollbars="false"
    android:clipToPadding="false"
    android:fillViewport="true">

    <LinearLayout
        android:id="@+id/content"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:orientation="vertical"
        android:paddingStart="20dp"
        android:paddingEnd="20dp"
        android:paddingTop="24dp"
        android:paddingBottom="36dp"/>
</ScrollView>
EOF

# ---------------------------------------------------------------------------
# 6. Kotlin: хранилище расписания (SharedPreferences)
# ---------------------------------------------------------------------------
cat > app/src/main/java/com/poco/schedulewidget/ScheduleRepo.kt <<'EOF'
package com.poco.schedulewidget

import android.content.Context
import java.time.LocalDate

/** Один звонок: минуты от полуночи. */
data class Bell(val start: Int, val end: Int) {
    val startText: String get() = fmt(start)
    val endText: String get() = fmt(end)

    companion object {
        fun fmt(m: Int): String = "%02d:%02d".format(m / 60, m % 60)
    }
}

/** Всё расписание живёт в SharedPreferences. Форматы толерантные к вводу. */
object ScheduleRepo {
    private const val PREFS = "schedule_widget_prefs"
    private const val KEY_BELLS = "bells"
    private const val KEY_OVERRIDE = "day_override"
    private fun keyDay(i: Int) = "lessons_$i"

    val DAY_SHORT = arrayOf("ПН", "ВТ", "СР", "ЧТ", "ПТ", "СБ")
    val DAY_FULL = arrayOf("Понедельник", "Вторник", "Среда", "Четверг", "Пятница", "Суббота")

    val DEFAULT_BELLS = listOf(
        "08:30-09:15",
        "09:25-10:10",
        "10:25-11:10",
        "11:25-12:10",
        "12:20-13:05",
        "13:15-14:00",
        "14:10-14:55"
    ).joinToString("\n")

    val DEFAULT_LESSONS = arrayOf(
        "Разговоры о важном\nАлгебра\nРусский язык\nЛитература\nАнглийский язык\nФизкультура",
        "Геометрия\nФизика\nХимия\nИстория\nРусский язык\nИнформатика",
        "Алгебра\nБиология\nГеография\nЛитература\nОбществознание\nТехнология",
        "Физика\nАлгебра\nАнглийский язык\nХимия\nФизкультура\nОБЗР",
        "История\nГеометрия\nРусский язык\nМузыка\nИнформатика\nЛитература",
        "Обществознание\nФизкультура\nБиология\nАлгебра\nАнглийский язык"
    )

    private fun prefs(c: Context) = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun lessonsRaw(c: Context, day: Int): String =
        prefs(c).getString(keyDay(day), DEFAULT_LESSONS[day]) ?: DEFAULT_LESSONS[day]

    fun bellsRaw(c: Context): String =
        prefs(c).getString(KEY_BELLS, DEFAULT_BELLS) ?: DEFAULT_BELLS

    fun saveLessons(c: Context, day: Int, raw: String) {
        prefs(c).edit().putString(keyDay(day), raw.trim()).apply()
    }

    fun saveBells(c: Context, raw: String) {
        prefs(c).edit().putString(KEY_BELLS, raw.trim()).apply()
    }

    /** -1 = автоматически «сегодня»; 0..5 = день, выбранный кнопкой на виджете. */
    fun override(c: Context): Int = prefs(c).getInt(KEY_OVERRIDE, -1)

    fun setOverride(c: Context, v: Int) {
        prefs(c).edit().putInt(KEY_OVERRIDE, v).apply()
    }

    /** Каждый урок с новой строки; ведущая нумерация «1. » при вводе отбрасывается. */
    fun parseLessons(raw: String): List<String> = raw.lines()
        .map { it.trim().replace(Regex("^\\d+[.)]\\s*"), "") }
        .filter { it.isNotEmpty() }

    fun lessons(c: Context, day: Int): List<String> = parseLessons(lessonsRaw(c, day))

    /** «08:30-09:15», допускаются точки вместо двоеточий и тире –— вместо дефиса. */
    fun parseBells(raw: String): List<Bell> {
        val re = Regex("^(\\d{1,2})[:.](\\d{2})\\s*[-–—]\\s*(\\d{1,2})[:.](\\d{2})$")
        return raw.lines().mapNotNull { line ->
            val m = re.matchEntire(line.trim()) ?: return@mapNotNull null
            val (h1, m1, h2, m2) = m.destructured
            val s = h1.toInt() * 60 + m1.toInt()
            val e = h2.toInt() * 60 + m2.toInt()
            if (h1.toInt() in 0..23 && h2.toInt() in 0..23 &&
                m1.toInt() in 0..59 && m2.toInt() in 0..59 && s < e
            ) Bell(s, e) else null
        }.sortedBy { it.start }
    }

    fun bells(c: Context): List<Bell> =
        parseBells(bellsRaw(c)).ifEmpty { parseBells(DEFAULT_BELLS) }

    /** Пн=0 … Вс=6. */
    fun todayIndex(): Int = LocalDate.now().dayOfWeek.value - 1

    fun displayedDay(c: Context): Int {
        val o = override(c)
        if (o in 0..5) return o
        val t = todayIndex()
        return if (t <= 5) t else 0 // воскресенье — показываем план на понедельник
    }

    fun isAuto(c: Context): Boolean = override(c) !in 0..5

    data class NextInfo(val dayLabel: String, val whenLabel: String, val bell: Bell, val lesson: String)

    /** Первый урок ближайшего следующего дня с уроками (вс пропускается). */
    fun nextLessonAfter(c: Context, fromDay: Int): NextInfo? {
        for (step in 1..7) {
            val d = (fromDay + step) % 7
            if (d == 6) continue
            val ls = lessons(c, d)
            if (ls.isNotEmpty()) {
                val b = bells(c).firstOrNull() ?: return null
                val whenLabel = if (step == 1 && fromDay == todayIndex()) "Завтра" else DAY_SHORT[d]
                return NextInfo(DAY_SHORT[d], whenLabel, b, ls.first())
            }
        }
        return null
    }
}
EOF

# ---------------------------------------------------------------------------
# 6a. Unit-тесты парсинга расписания
# ---------------------------------------------------------------------------
cat > app/src/test/java/com/poco/schedulewidget/ScheduleRepoTest.kt <<'EOF'
package com.poco.schedulewidget

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ScheduleRepoTest {

    @Test
    fun parsesAndSortsBellRanges() {
        val bells = ScheduleRepo.parseBells("09:25-10:10\n08:30-09:15")
        assertEquals(listOf(Bell(510, 555), Bell(565, 610)), bells)
        assertEquals("08:30", bells.first().startText)
        assertEquals("10:10", bells.last().endText)
    }

    @Test
    fun acceptsDotSeparatorsAndUnicodeDashes() {
        val bells = ScheduleRepo.parseBells("8.30–9.15\n09:25—10:10")
        assertEquals(listOf(Bell(510, 555), Bell(565, 610)), bells)
    }

    @Test
    fun rejectsInvalidTimesAndNonPositiveIntervals() {
        val bells = ScheduleRepo.parseBells(
            "24:00-24:30\n08:60-09:15\n09:00-09:00\n09:30-09:00\nnot a bell"
        )
        assertTrue(bells.isEmpty())
    }

    @Test
    fun parsesLessonsAndRemovesManualNumbering() {
        val lessons = ScheduleRepo.parseLessons(" 1. Алгебра\n2) Физика\n\n  Литература ")
        assertEquals(listOf("Алгебра", "Физика", "Литература"), lessons)
    }
}
EOF

# ---------------------------------------------------------------------------
# 7. Kotlin: движок состояния (статус, прогресс, список со спанами)
# ---------------------------------------------------------------------------
cat > app/src/main/java/com/poco/schedulewidget/ScheduleEngine.kt <<'EOF'
package com.poco.schedulewidget

import android.content.Context
import android.graphics.Typeface
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.style.ForegroundColorSpan
import android.text.style.StrikethroughSpan
import android.text.style.StyleSpan
import java.time.LocalTime
import kotlin.math.ceil

object Palette {
    val BLUE = 0xFF3D7BFF.toInt()
    val TRACK = 0xFF1A2440.toInt()
    val WHITE = 0xFFFFFFFF.toInt()
    val TEXT = 0xFFC9D2E3.toInt()
    val GRAY = 0xFF8B93A7.toInt()
    val PAST = 0xFF5A6376.toInt()
}

enum class RingMode { PROGRESS, DONE, PLAN, EMPTY }

data class WidgetState(
    val dayIndex: Int,
    val dayLabel: String,
    val isAuto: Boolean,
    val isToday: Boolean,
    val status: String,
    val icon: String,
    val main: String,
    val ringMode: RingMode,
    val ringProgress: Float,
    val ringCenter: String,
    val ringSub: String,
    val nextTime: String,
    val nextName: String,
    val list: CharSequence
)

object ScheduleEngine {

    fun compute(context: Context, now: LocalTime = LocalTime.now()): WidgetState {
        val day = ScheduleRepo.displayedDay(context)
        val auto = ScheduleRepo.isAuto(context)
        val today = ScheduleRepo.todayIndex()
        val isToday = auto && today == day
        val lessons = ScheduleRepo.lessons(context, day)
        val bells = ScheduleRepo.bells(context)
        val pairs = lessons.zip(bells)
        val nowM = now.hour * 60 + now.minute + now.second / 60f
        val label = ScheduleRepo.DAY_SHORT[day]

        fun nextInfo(from: Int): Pair<String, String> {
            val n = ScheduleRepo.nextLessonAfter(context, from)
            return if (n != null) "${n.whenLabel} · ${n.bell.startText}" to "Первый · ${n.lesson}"
            else "—" to "Уроков нет"
        }

        // День без уроков
        if (pairs.isEmpty()) {
            val (t, n) = if (isToday || today == 6) nextInfo(day) else "Нет звонков" to "Добавьте уроки"
            val placeholder = SpannableStringBuilder("Уроков нет").apply {
                setSpan(ForegroundColorSpan(Palette.GRAY), 0, length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
            }
            return WidgetState(
                day, label, auto, isToday,
                if (isToday) "ВЫХОДНОЙ" else "ПЛАН УРОКОВ", "▶", "Уроков нет",
                RingMode.EMPTY, 0f, "0", "ур.", t, n, placeholder
            )
        }

        // Просмотр другого дня (кнопка ↻): план, кольцо = число уроков
        if (!isToday) {
            val first = pairs.first()
            val last = pairs.last()
            val status = if (auto && today == 6) "ЗАВТРА · ПОНЕДЕЛЬНИК" else "ПЛАН УРОКОВ"
            return WidgetState(
                day, label, auto, false, status, "▶", lessons.first(),
                RingMode.PLAN, 1f, lessons.size.toString(), "ур.",
                "${first.second.startText} – ${last.second.endText}",
                "Всего уроков: ${lessons.size}",
                buildList(lessons, accent = 0, past = 0)
            )
        }

        // Сегодня, до первого звонка
        val first = pairs.first()
        if (nowM < first.second.start) {
            val mins = ceil(first.second.start - nowM).toInt()
            val (c, s) = left(mins)
            val p = ((nowM - (first.second.start - 60f)) / 60f).coerceIn(0.03f, 1f)
            return WidgetState(
                day, label, true, true, "УРОКИ СКОРО", "▶", lessons.first(),
                RingMode.PROGRESS, p, c, s,
                "${first.second.startText} – ${first.second.endText}",
                "Первый · ${lessons.first()}",
                buildList(lessons, accent = 0, past = 0)
            )
        }

        for (i in pairs.indices) {
            val (name, b) = pairs[i]
            if (nowM < b.end) {
                if (nowM >= b.start) {
                    // Идёт урок i
                    val p = (nowM - b.start) / (b.end - b.start)
                    val (c, s) = left(ceil(b.end - nowM).toInt())
                    val nt: String
                    val nn: String
                    if (i + 1 < pairs.size) {
                        val nb = pairs[i + 1].second
                        nt = "${nb.startText} – ${nb.endText}"
                        nn = "Далее · ${pairs[i + 1].first}"
                    } else {
                        val x = nextInfo(day); nt = x.first; nn = x.second
                    }
                    return WidgetState(
                        day, label, true, true, "ИДЁТ УРОК", "❚❚", name,
                        RingMode.PROGRESS, p.coerceIn(0f, 1f), c, s, nt, nn,
                        buildList(lessons, accent = i, past = i)
                    )
                }
            } else if (i + 1 < pairs.size && nowM < pairs[i + 1].second.start) {
                // Перемена после урока i
                val nb = pairs[i + 1].second
                val p = (nowM - b.end) / (nb.start - b.end)
                val (c, s) = left(ceil(nb.start - nowM).toInt())
                return WidgetState(
                    day, label, true, true, "ПЕРЕМЕНА", "▶", pairs[i + 1].first,
                    RingMode.PROGRESS, p.coerceIn(0f, 1f), c, s,
                    "${nb.startText} – ${nb.endText}",
                    "Следующий · ${pairs[i + 1].first}",
                    buildList(lessons, accent = i + 1, past = i + 1)
                )
            }
        }

        // Все уроки закончились: полное кольцо с белой галочкой
        val x = nextInfo(day)
        return WidgetState(
            day, label, true, true, "УРОКИ ЗАКОНЧИЛИСЬ", "▶", "Уроков нет",
            RingMode.DONE, 1f, "", "", x.first, x.second,
            buildList(lessons, accent = -1, past = lessons.size)
        )
    }

    private fun left(mins: Int): Pair<String, String> =
        if (mins >= 60) Pair("${mins / 60}ч", "${mins % 60}м") else Pair(mins.toString(), "мин")

    /** Нумерованный список: пройденные — зачёркнуты, текущий/ближайший — синий жирный. */
    private fun buildList(lessons: List<String>, accent: Int, past: Int): CharSequence {
        val sb = SpannableStringBuilder()
        lessons.forEachIndexed { i, name ->
            if (i > 0) sb.append('\n')
            val from = sb.length
            sb.append("${i + 1}. ").append(name)
            val to = sb.length
            val color = when {
                i == accent -> Palette.BLUE
                i < past -> Palette.PAST
                else -> Palette.TEXT
            }
            sb.setSpan(ForegroundColorSpan(color), from, to, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
            if (i == accent) sb.setSpan(StyleSpan(Typeface.BOLD), from, to, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
            if (i < past) sb.setSpan(StrikethroughSpan(), from, to, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
        }
        return sb
    }
}
EOF

# ---------------------------------------------------------------------------
# 8. Kotlin: рендер RemoteViews + кольцо прогресса через Canvas в Bitmap
# ---------------------------------------------------------------------------
cat > app/src/main/java/com/poco/schedulewidget/WidgetRenderer.kt <<'EOF'
package com.poco.schedulewidget

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Typeface
import android.widget.RemoteViews

object WidgetRenderer {

    private val FLAGS = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE

    fun build(context: Context, state: WidgetState): RemoteViews {
        val rv = RemoteViews(context.packageName, R.layout.widget_schedule)
        rv.setTextViewText(R.id.status, state.status)
        rv.setTextViewText(R.id.icon, state.icon)
        rv.setTextViewText(R.id.current, state.main)
        rv.setTextViewText(R.id.day, if (state.isAuto) state.dayLabel else state.dayLabel + " ↺")
        rv.setTextColor(R.id.day, if (state.isAuto) Palette.GRAY else Palette.BLUE)
        rv.setTextViewText(R.id.lessons, state.list)
        rv.setTextViewText(R.id.next_time, state.nextTime)
        rv.setTextViewText(R.id.next_name, state.nextName)
        rv.setImageViewBitmap(R.id.ring, ringBitmap(context, state))

        // Тап по виджету — экран настроек
        rv.setOnClickPendingIntent(
            R.id.root,
            PendingIntent.getActivity(
                context, 10,
                Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                FLAGS
            )
        )
        // Круглая кнопка — следующий день по кругу прямо на рабочем столе
        rv.setOnClickPendingIntent(
            R.id.btn_next_day,
            PendingIntent.getBroadcast(
                context, 11,
                Intent(context, ScheduleWidgetProvider::class.java).setAction(ScheduleWidgetProvider.ACTION_CYCLE),
                FLAGS
            )
        )
        // Тап по дню недели — возврат к «сегодня»
        rv.setOnClickPendingIntent(
            R.id.day,
            PendingIntent.getBroadcast(
                context, 12,
                Intent(context, ScheduleWidgetProvider::class.java).setAction(ScheduleWidgetProvider.ACTION_RESET),
                FLAGS
            )
        )
        return rv
    }

    /** Кольцо прогресса рисуется программно: Canvas -> Bitmap -> ImageView. */
    fun ringBitmap(context: Context, state: WidgetState): Bitmap {
        val d = context.resources.displayMetrics.density
        val size = Math.round(44 * d).coerceAtLeast(64)
        val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val stroke = 4.2f * d
        val inset = stroke / 2f + d
        val oval = RectF(inset, inset, size - inset, size - inset)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = stroke
            strokeCap = Paint.Cap.ROUND
        }

        paint.color = Palette.TRACK
        canvas.drawArc(oval, 0f, 360f, false, paint)

        when (state.ringMode) {
            RingMode.DONE -> {
                paint.color = Palette.BLUE
                canvas.drawArc(oval, -90f, 360f, false, paint)
                val check = Path().apply {
                    moveTo(size * 0.30f, size * 0.52f)
                    lineTo(size * 0.44f, size * 0.65f)
                    lineTo(size * 0.72f, size * 0.36f)
                }
                val cp = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    style = Paint.Style.STROKE
                    strokeWidth = 3.6f * d
                    strokeCap = Paint.Cap.ROUND
                    strokeJoin = Paint.Join.ROUND
                    color = Palette.WHITE
                }
                canvas.drawPath(check, cp)
            }
            RingMode.PLAN -> {
                paint.color = Palette.BLUE
                canvas.drawArc(oval, -90f, 360f, false, paint)
                drawCenter(canvas, size, d, state.ringCenter, state.ringSub, Palette.WHITE)
            }
            RingMode.PROGRESS -> {
                val sweep = state.ringProgress.coerceIn(0f, 1f) * 360f
                if (sweep > 0.5f) {
                    paint.color = Palette.BLUE
                    canvas.drawArc(oval, -90f, sweep, false, paint)
                }
                drawCenter(canvas, size, d, state.ringCenter, state.ringSub, Palette.WHITE)
            }
            RingMode.EMPTY -> drawCenter(canvas, size, d, state.ringCenter, state.ringSub, Palette.GRAY)
        }
        return bmp
    }

    private fun drawCenter(canvas: Canvas, size: Int, d: Float, text: String, sub: String, color: Int) {
        if (text.isEmpty()) return
        val cx = size / 2f
        val cy = size / 2f
        val num = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            this.color = color
            textSize = 12.5f * d
            typeface = Typeface.create("sans-serif-medium", Typeface.BOLD)
            textAlign = Paint.Align.CENTER
        }
        if (sub.isEmpty()) {
            canvas.drawText(text, cx, cy + num.textSize * 0.36f, num)
        } else {
            val sp = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                this.color = Palette.GRAY
                textSize = 6.5f * d
                typeface = Typeface.create("sans-serif", Typeface.NORMAL)
                textAlign = Paint.Align.CENTER
            }
            canvas.drawText(text, cx, cy + num.textSize * 0.12f, num)
            canvas.drawText(sub, cx, cy + num.textSize * 0.12f + 7.8f * d, sp)
        }
    }
}
EOF

# ---------------------------------------------------------------------------
# 9. Kotlin: провайдер виджета + ежеминутный AlarmManager для HyperOS
# ---------------------------------------------------------------------------
cat > app/src/main/java/com/poco/schedulewidget/ScheduleWidgetProvider.kt <<'EOF'
package com.poco.schedulewidget

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle

class ScheduleWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        updateAll(context)
    }

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ACTION_CYCLE -> {
                val next = (ScheduleRepo.displayedDay(context) + 1) % 6
                // В воскресенье автоматический день — понедельник (индекс 0).
                val today = ScheduleRepo.todayIndex()
                val automaticDay = if (today == 6) 0 else today
                // Докрутили до сегодняшнего дня — возвращаемся в авторежим.
                ScheduleRepo.setOverride(context, if (next == automaticDay) -1 else next)
                updateAll(context)
            }
            ACTION_RESET -> {
                ScheduleRepo.setOverride(context, -1)
                updateAll(context)
            }
            ACTION_TICK,
            Intent.ACTION_BOOT_COMPLETED,
            "android.intent.action.QUICKBOOT_POWERON",
            "com.htc.intent.action.QUICKBOOT_POWERON",
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            AppWidgetManager.ACTION_APPWIDGET_UPDATE -> updateAll(context)
            else -> super.onReceive(context, intent)
        }
    }

    override fun onEnabled(context: Context) {
        scheduleTick(context)
    }

    override fun onDisabled(context: Context) {
        cancelTick(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle?
    ) {
        updateAll(context)
    }

    companion object {
        const val ACTION_TICK = "com.poco.schedulewidget.TICK"
        const val ACTION_CYCLE = "com.poco.schedulewidget.CYCLE_DAY"
        const val ACTION_RESET = "com.poco.schedulewidget.RESET_DAY"
        const val ACTION_PREVIEW = "com.poco.schedulewidget.PREVIEW_CHANGED"

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, ScheduleWidgetProvider::class.java))
            if (ids.isNotEmpty()) {
                val state = ScheduleEngine.compute(context)
                manager.updateAppWidget(ids, WidgetRenderer.build(context, state))
                scheduleTick(context)
            } else {
                cancelTick(context)
            }
            // Живой предпросмотр в MainActivity обновляется тем же сигналом
            context.sendBroadcast(Intent(ACTION_PREVIEW).setPackage(context.packageName))
        }

        /**
         * Ежеминутный тик, выровненный на границу минуты.
         * setExactAndAllowWhileIdle — чтобы шкала не зависала в Doze/HyperOS;
         * при запрете точных будильников — откат на setAndAllowWhileIdle.
         */
        fun scheduleTick(context: Context) {
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val pi = tickIntent(context)
            val triggerAt = (System.currentTimeMillis() / 60_000L + 1) * 60_000L + 300L
            val canExact = if (Build.VERSION.SDK_INT >= 31) am.canScheduleExactAlarms() else true
            try {
                if (canExact) am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pi)
                else am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pi)
            } catch (_: SecurityException) {
                try {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pi)
                } catch (_: Exception) {
                }
            }
        }

        fun cancelTick(context: Context) {
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            am.cancel(tickIntent(context))
        }

        private fun tickIntent(context: Context): PendingIntent =
            PendingIntent.getBroadcast(
                context, 100,
                Intent(context, ScheduleWidgetProvider::class.java).setAction(ACTION_TICK),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
    }
}
EOF

# ---------------------------------------------------------------------------
# 10. Kotlin: тёмный экран настроек с живым предпросмотром виджета
# ---------------------------------------------------------------------------
cat > app/src/main/java/com/poco/schedulewidget/MainActivity.kt <<'EOF'
package com.poco.schedulewidget

import android.app.Activity
import android.app.AlarmManager
import android.app.AlertDialog
import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.res.ColorStateList
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.Drawable
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.RippleDrawable
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.Settings
import android.text.Editable
import android.text.InputType
import android.text.TextWatcher
import android.view.Gravity
import android.view.ViewGroup
import android.view.WindowInsets
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast

class MainActivity : Activity() {

    private val MP = ViewGroup.LayoutParams.MATCH_PARENT
    private val WC = ViewGroup.LayoutParams.WRAP_CONTENT

    private val C_CARD = 0xFF0D1119.toInt()
    private val C_STROKE = 0xFF1B2231.toInt()
    private val C_FIELD = 0xFF090D15.toInt()
    private val C_FIELD_STROKE = 0xFF222B3E.toInt()
    private val C_DIM = 0xFF6C7690.toInt()
    private val C_GRAY = 0xFF8B93A7.toInt()
    private val C_GREEN = 0xFF2FD08C.toInt()
    private val C_AMBER = 0xFFFFB224.toInt()
    private val C_RED = 0xFFFF5C5C.toInt()

    private val edited = arrayOfNulls<String>(6)
    private var bellsDraft = ""
    private var selectedDay = 0

    private lateinit var scroll: ScrollView
    private lateinit var content: LinearLayout
    private lateinit var previewBox: FrameLayout
    private lateinit var dayTitle: TextView
    private lateinit var dayBadge: TextView
    private lateinit var lessonsEdit: EditText
    private lateinit var bellsEdit: EditText
    private lateinit var bellsStatus: TextView
    private lateinit var saveBtn: TextView
    private lateinit var exactStatus: TextView
    private lateinit var batteryStatus: TextView
    private val chips = mutableListOf<TextView>()

    private val liveReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            refreshPreview()
        }
    }

    // ------------------------------------------------------------------ life

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        for (i in 0..5) edited[i] = ScheduleRepo.lessonsRaw(this, i)
        bellsDraft = ScheduleRepo.bellsRaw(this)
        val t = ScheduleRepo.todayIndex()
        selectedDay = if (t in 0..5) t else 0

        buildUi()
        applyInsets()

        lessonsEdit.setText(edited[selectedDay] ?: "")
        bellsEdit.setText(bellsDraft)
        refreshChips()
        updateDayHeader()
        updateValidation()
        updateDirty()
        refreshPreview()
        refreshSystemRows()
    }

    override fun onNewIntent(intent: Intent?) {
        super.onNewIntent(intent)
        refreshPreview()
    }

    override fun onResume() {
        super.onResume()
        val f = IntentFilter().apply {
            addAction(Intent.ACTION_TIME_TICK)
            addAction(ScheduleWidgetProvider.ACTION_PREVIEW)
        }
        if (Build.VERSION.SDK_INT >= 33) {
            registerReceiver(liveReceiver, f, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(liveReceiver, f)
        }
        refreshPreview()
        refreshSystemRows()
    }

    override fun onPause() {
        super.onPause()
        try {
            unregisterReceiver(liveReceiver)
        } catch (_: Exception) {
        }
    }

    @Suppress("DEPRECATION", "MissingSuperCall")
    override fun onBackPressed() {
        if (isDirty()) {
            AlertDialog.Builder(this)
                .setTitle("Несохранённые изменения")
                .setMessage("Сохранить расписание перед выходом?")
                .setPositiveButton("Сохранить") { _, _ -> save(); finish() }
                .setNegativeButton("Не сохранять") { _, _ -> finish() }
                .setNeutralButton("Отмена", null)
                .show()
        } else {
            super.onBackPressed()
        }
    }

    // ------------------------------------------------------------- helpers

    private fun dp(v: Int): Int = Math.round(v * resources.displayMetrics.density)
    private fun dpf(v: Float): Float = v * resources.displayMetrics.density

    private fun lp(w: Int = MP, h: Int = WC, weight: Float = 0f): LinearLayout.LayoutParams =
        LinearLayout.LayoutParams(w, h, weight)

    private fun tv(text: String, sp: Float, color: Int, bold: Boolean = false, ls: Float = 0f): TextView =
        TextView(this).apply {
            this.text = text
            textSize = sp
            setTextColor(color)
            letterSpacing = ls
            includeFontPadding = false
            if (bold) typeface = Typeface.create("sans-serif-medium", Typeface.BOLD)
        }

    private fun shape(color: Int, rad: Float, strokeColor: Int = 0, strokeWidth: Int = 1): GradientDrawable =
        GradientDrawable().apply {
            cornerRadius = dpf(rad)
            setColor(color)
            if (strokeColor != 0) setStroke(dp(strokeWidth), strokeColor)
        }

    private fun rip(content: Drawable, rad: Float, rippleColor: Int = 0x40FFFFFF): RippleDrawable =
        RippleDrawable(ColorStateList.valueOf(rippleColor), content, shape(Color.WHITE, rad))

    private fun btn(text: String, filled: Boolean, small: Boolean = false, onClick: () -> Unit): TextView =
        tv(text, if (small) 12f else 14f, if (filled) Color.WHITE else 0xFFD9E0EF.toInt(), true).apply {
            gravity = Gravity.CENTER
            val pad = if (small) dp(9) else dp(13)
            setPadding(dp(14), pad, dp(14), pad)
            background = if (filled) rip(shape(Palette.BLUE, 15f), 15f)
            else rip(shape(0xFF131826.toInt(), 15f, 0xFF26304A.toInt()), 15f, 0x553D7BFF)
            setOnClickListener { onClick() }
        }

    private fun card(): LinearLayout = LinearLayout(this).apply {
        orientation = LinearLayout.VERTICAL
        background = shape(C_CARD, 20f, C_STROKE)
        setPadding(dp(16), dp(16), dp(16), dp(16))
    }

    private fun sectionHeader(title: String, right: TextView? = null): LinearLayout {
        val row = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        row.addView(tv(title, 11f, C_DIM, true, 0.14f), lp(0, WC, 1f))
        if (right != null) row.addView(right)
        return row
    }

    private fun watcher(fn: (String) -> Unit): TextWatcher = object : TextWatcher {
        override fun beforeTextChanged(s: CharSequence?, a: Int, b: Int, c: Int) {}
        override fun onTextChanged(s: CharSequence?, a: Int, b: Int, c: Int) {}
        override fun afterTextChanged(s: Editable?) {
            fn(s?.toString() ?: "")
        }
    }

    private fun toast(msg: String, long: Boolean = false) {
        Toast.makeText(this, msg, if (long) Toast.LENGTH_LONG else Toast.LENGTH_SHORT).show()
    }

    private fun plural(n: Int): String {
        val m10 = n % 10
        val m100 = n % 100
        val w = when {
            m10 == 1 && m100 != 11 -> "урок"
            m10 in 2..4 && m100 !in 12..14 -> "урока"
            else -> "уроков"
        }
        return "$n $w"
    }

    // ------------------------------------------------------------------ UI

    private fun buildUi() {
        setContentView(R.layout.activity_main)
        scroll = findViewById(R.id.scroll)
        content = findViewById(R.id.content)

        // Шапка
        val titleRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        titleRow.addView(tv("Расписание", 30f, Color.WHITE, true), lp(0, WC, 1f))
        titleRow.addView(tv("v1.0", 11f, C_DIM, true).apply {
            background = shape(0xFF121724.toInt(), 9f, C_STROKE)
            setPadding(dp(9), dp(5), dp(9), dp(5))
        })
        content.addView(titleRow)
        content.addView(tv("ВИДЖЕТ УРОКОВ · 4×2 · HYPEROS · POCO X8 PRO", 10.5f, Palette.BLUE, true, 0.12f).apply {
            setPadding(0, dp(6), 0, 0)
        })

        // Живой предпросмотр: настоящие RemoteViews поверх синего свечения
        val live = tv("● ОБНОВЛЯЕТСЯ САМ", 10f, Palette.BLUE, true, 0.1f)
        content.addView(sectionHeader("ПРЕДПРОСМОТР", live).apply { setPadding(0, dp(22), 0, dp(10)) })

        val glow = GradientDrawable().apply {
            gradientType = GradientDrawable.RADIAL_GRADIENT
            gradientRadius = dpf(240f)
            colors = intArrayOf(0xFF111C38.toInt(), 0xFF000000.toInt())
        }
        val wrap = FrameLayout(this).apply {
            background = glow
            setPadding(dp(12), dp(14), dp(12), dp(14))
        }
        previewBox = FrameLayout(this)
        wrap.addView(previewBox, FrameLayout.LayoutParams(MP, dp(150)))
        content.addView(wrap, lp())
        content.addView(
            tv("Так виджет выглядит на рабочем столе — кнопки внутри предпросмотра работают по-настоящему.", 11.5f, C_DIM).apply {
                setPadding(dp(4), dp(8), dp(4), 0)
                setLineSpacing(dpf(2f), 1f)
            }
        )

        // Быстрые действия
        content.addView(btn("+  Добавить виджет на рабочий стол", true) { pinWidget() }, lp().apply { topMargin = dp(14) })
        val actionsRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        actionsRow.addView(
            btn("Обновить сейчас", false) {
                ScheduleWidgetProvider.updateAll(this)
                refreshPreview()
                toast("Виджет обновлён")
            },
            lp(0, WC, 1f).apply { marginEnd = dp(8) }
        )
        actionsRow.addView(
            btn("Показать сегодня", false) {
                ScheduleRepo.setOverride(this, -1)
                ScheduleWidgetProvider.updateAll(this)
                refreshPreview()
                toast("На виджете — сегодня")
            },
            lp(0, WC, 1f)
        )
        content.addView(actionsRow, lp().apply { topMargin = dp(8) })

        // Карточка: уроки по дням
        val lessonsCard = card()
        dayBadge = tv("", 11f, Palette.BLUE, true)
        lessonsCard.addView(sectionHeader("УРОКИ ПО ДНЯМ", dayBadge))
        val chipsRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        ScheduleRepo.DAY_SHORT.forEachIndexed { i, d ->
            val chip = tv(d, 12.5f, C_GRAY, true).apply {
                gravity = Gravity.CENTER
                setPadding(0, dp(11), 0, dp(11))
                setOnClickListener {
                    selectedDay = i
                    lessonsEdit.setText(edited[i] ?: "")
                    lessonsEdit.setSelection(0)
                    refreshChips()
                    updateDayHeader()
                    updateValidation()
                    updateDirty()
                }
            }
            chips += chip
            chipsRow.addView(chip, lp(0, WC, 1f).apply { if (i < 5) marginEnd = dp(6) })
        }
        lessonsCard.addView(chipsRow, lp().apply { topMargin = dp(12) })
        dayTitle = tv("", 16f, Color.WHITE, true)
        lessonsCard.addView(dayTitle, lp().apply { topMargin = dp(14) })
        lessonsEdit = EditText(this).apply {
            background = shape(C_FIELD, 14f, C_FIELD_STROKE)
            setPadding(dp(13), dp(12), dp(13), dp(12))
            setTextColor(Color.WHITE)
            setHintTextColor(0xFF4E5870.toInt())
            textSize = 14f
            setLineSpacing(dpf(3f), 1f)
            gravity = Gravity.TOP or Gravity.START
            minLines = 6
            hint = "Алгебра\nГеометрия\nФизика…"
            inputType = InputType.TYPE_CLASS_TEXT or
                InputType.TYPE_TEXT_FLAG_MULTI_LINE or
                InputType.TYPE_TEXT_FLAG_CAP_SENTENCES
            addTextChangedListener(watcher {
                edited[selectedDay] = it
                updateDayHeader()
                updateValidation()
                updateDirty()
            })
        }
        lessonsCard.addView(lessonsEdit, lp().apply { topMargin = dp(10) })
        lessonsCard.addView(
            tv("Каждый урок — с новой строки. Номера на виджете проставятся сами.", 11f, C_DIM).apply {
                setPadding(0, dp(8), 0, 0)
            }
        )
        content.addView(lessonsCard, lp().apply { topMargin = dp(18) })

        // Карточка: время звонков
        val bellsCard = card()
        bellsCard.addView(sectionHeader("ВРЕМЯ ЗВОНКОВ"))
        bellsEdit = EditText(this).apply {
            background = shape(C_FIELD, 14f, C_FIELD_STROKE)
            setPadding(dp(13), dp(12), dp(13), dp(12))
            setTextColor(Color.WHITE)
            setHintTextColor(0xFF4E5870.toInt())
            textSize = 14f
            typeface = Typeface.MONOSPACE
            setLineSpacing(dpf(3f), 1f)
            gravity = Gravity.TOP or Gravity.START
            minLines = 7
            hint = "08:30-09:15\n09:25-10:10…"
            inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_MULTI_LINE
            addTextChangedListener(watcher {
                bellsDraft = it
                updateValidation()
                updateDirty()
            })
        }
        bellsCard.addView(bellsEdit, lp().apply { topMargin = dp(12) })
        bellsStatus = tv("", 12f, C_GREEN).apply { setLineSpacing(dpf(3f), 1f) }
        bellsCard.addView(bellsStatus, lp().apply { topMargin = dp(10) })
        bellsCard.addView(
            tv("Формат: 08:30-09:15 · один звонок на строку · общий для всех дней.", 11f, C_DIM).apply {
                setPadding(0, dp(8), 0, 0)
            }
        )
        content.addView(bellsCard, lp().apply { topMargin = dp(12) })

        // Сохранение
        saveBtn = btn("Сохранить расписание", true) { save() }
        content.addView(saveBtn, lp().apply { topMargin = dp(16) })
        content.addView(
            tv("Загрузить пример расписания", 12f, C_GRAY, true).apply {
                gravity = Gravity.CENTER
                setPadding(dp(12), dp(12), dp(12), dp(4))
                setOnClickListener { loadExample() }
            },
            lp()
        )

        // Карточка: надёжность на HyperOS
        val sysCard = card()
        sysCard.addView(sectionHeader("НАДЁЖНОСТЬ НА HYPEROS"))
        sysCard.addView(
            tv("Чтобы шкала прогресса шла каждую минуту и виджет переживал перезагрузку, проверьте три пункта:", 11.5f, C_DIM).apply {
                setPadding(0, dp(8), 0, dp(4))
                setLineSpacing(dpf(2f), 1f)
            }
        )
        exactStatus = systemRow(sysCard, "Точные будильники", "Обновление ровно в начале каждой минуты", "Разрешить") { requestExact() }
        batteryStatus = systemRow(sysCard, "Батарея без ограничений", "HyperOS не будет усыплять обновления", "Отключить лимит") { requestBattery() }
        systemRow(sysCard, "Автозапуск", "После перезагрузки телефона (настройки MIUI/HyperOS)", "Открыть") { openAutostart() }.apply {
            text = "• Проверьте вручную: Расписание → Автозапуск"
            setTextColor(C_AMBER)
        }
        content.addView(sysCard, lp().apply { topMargin = dp(18) })

        // Подвал
        content.addView(
            tv(
                "Как добавить вручную: долгий тап по рабочему столу → «Виджеты» → «Расписание 4×2».\n\n" +
                    "Кнопка ↻ на виджете листает дни ПН–СБ по кругу. Тап по дню недели возвращает сегодня. Тап по виджету открывает этот экран.",
                11.5f, C_DIM
            ).apply {
                setLineSpacing(dpf(3f), 1f)
                setPadding(0, dp(18), 0, 0)
            }
        )
        content.addView(
            tv("ScheduleWidget · Kotlin 2.0.21 · AGP 8.7.2 · minSdk 26 · targetSdk 35", 10.5f, 0xFF3E4760.toInt(), false, 0.04f).apply {
                setPadding(0, dp(14), 0, 0)
            }
        )
    }

    private fun systemRow(parent: LinearLayout, title: String, sub: String, btnText: String, action: () -> Unit): TextView {
        val row = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(0, dp(10), 0, dp(6))
        }
        val left = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        left.addView(tv(title, 14f, Color.WHITE, true))
        left.addView(tv(sub, 11f, C_DIM).apply { setPadding(0, dp(3), dp(8), 0) })
        val status = tv("…", 11f, C_AMBER, true).apply { setPadding(0, dp(4), dp(8), 0) }
        left.addView(status)
        row.addView(left, lp(0, WC, 1f))
        row.addView(btn(btnText, false, true) { action() })
        parent.addView(row)
        return status
    }

    private fun applyInsets() {
        scroll.setOnApplyWindowInsetsListener { v, insets ->
            if (Build.VERSION.SDK_INT >= 30) {
                val b = insets.getInsets(WindowInsets.Type.systemBars())
                v.setPadding(b.left, b.top, b.right, b.bottom)
            } else {
                @Suppress("DEPRECATION")
                v.setPadding(
                    insets.systemWindowInsetLeft, insets.systemWindowInsetTop,
                    insets.systemWindowInsetRight, insets.systemWindowInsetBottom
                )
            }
            insets
        }
    }

    // -------------------------------------------------------------- state

    private fun refreshChips() {
        chips.forEachIndexed { i, c ->
            val sel = i == selectedDay
            c.background = if (sel) shape(Palette.BLUE, 12f)
            else shape(0xFF121724.toInt(), 12f, 0xFF212A3C.toInt())
            c.setTextColor(if (sel) Color.WHITE else C_GRAY)
        }
    }

    private fun updateDayHeader() {
        dayTitle.text = ScheduleRepo.DAY_FULL[selectedDay]
        dayBadge.text = plural(ScheduleRepo.parseLessons(edited[selectedDay] ?: "").size)
    }

    private fun updateValidation() {
        val bad = mutableListOf<Int>()
        var ok = 0
        bellsDraft.lines().forEachIndexed { idx, line ->
            val t = line.trim()
            if (t.isEmpty()) return@forEachIndexed
            if (ScheduleRepo.parseBells(t).isEmpty()) bad.add(idx + 1) else ok++
        }
        val bells = ScheduleRepo.parseBells(bellsDraft)
        val msgs = mutableListOf<String>()
        var color = C_GREEN
        if (ok == 0) {
            msgs += "⚠ Ни один звонок не распознан — применятся стандартные 08:30–14:55"
            color = C_AMBER
        } else if (bad.isNotEmpty()) {
            msgs += "⚠ Не распознаны строки: ${bad.joinToString(", ")} — формат 08:30-09:15"
            color = C_AMBER
        } else {
            msgs += "✓ Звонков: $ok · ${bells.first().startText} → ${bells.last().endText}"
        }
        for (i in 1 until bells.size) {
            if (bells[i].start < bells[i - 1].end) {
                msgs += "⚠ Интервалы пересекаются — проверьте время"
                color = C_AMBER
                break
            }
        }
        val lc = ScheduleRepo.parseLessons(edited[selectedDay] ?: "").size
        if (bells.isNotEmpty() && lc > bells.size) {
            msgs += "ℹ ${ScheduleRepo.DAY_FULL[selectedDay]}: уроков $lc, звонков ${bells.size} — лишние уроки останутся без времени"
            color = C_AMBER
        }
        bellsStatus.text = msgs.joinToString("\n")
        bellsStatus.setTextColor(color)
    }

    private fun isDirty(): Boolean {
        for (i in 0..5) {
            if ((edited[i] ?: "").trim() != ScheduleRepo.lessonsRaw(this, i).trim()) return true
        }
        return bellsDraft.trim() != ScheduleRepo.bellsRaw(this).trim()
    }

    private fun updateDirty() {
        saveBtn.text = if (isDirty()) "Сохранить изменения" else "Сохранить расписание"
    }

    private fun save() {
        for (i in 0..5) ScheduleRepo.saveLessons(this, i, edited[i] ?: "")
        ScheduleRepo.saveBells(this, bellsDraft)
        ScheduleWidgetProvider.updateAll(this)
        refreshPreview()
        updateDirty()
        updateValidation()
        toast("Сохранено — виджет обновлён ✓")
    }

    private fun loadExample() {
        for (i in 0..5) edited[i] = ScheduleRepo.DEFAULT_LESSONS[i]
        bellsDraft = ScheduleRepo.DEFAULT_BELLS
        lessonsEdit.setText(edited[selectedDay] ?: "")
        bellsEdit.setText(bellsDraft)
        updateDayHeader()
        updateValidation()
        updateDirty()
        toast("Пример загружен — нажмите «Сохранить»")
    }

    private fun refreshPreview() {
        val state = ScheduleEngine.compute(this)
        val rv = WidgetRenderer.build(this, state)
        val v = rv.apply(this, previewBox)
        previewBox.removeAllViews()
        previewBox.addView(v, FrameLayout.LayoutParams(MP, MP))
    }

    private fun refreshSystemRows() {
        val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        if (Build.VERSION.SDK_INT >= 31) {
            if (am.canScheduleExactAlarms()) {
                exactStatus.text = "✓ Разрешены"
                exactStatus.setTextColor(C_GREEN)
            } else {
                exactStatus.text = "✗ Запрещены — прогресс может запаздывать"
                exactStatus.setTextColor(C_RED)
            }
        } else {
            exactStatus.text = "✓ Не требуется на Android 8–11"
            exactStatus.setTextColor(C_GREEN)
        }
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        if (pm.isIgnoringBatteryOptimizations(packageName)) {
            batteryStatus.text = "✓ Без ограничений"
            batteryStatus.setTextColor(C_GREEN)
        } else {
            batteryStatus.text = "✗ Оптимизация включена — виджет может засыпать"
            batteryStatus.setTextColor(C_RED)
        }
    }

    // ------------------------------------------------------ system actions

    private fun pinWidget() {
        val mgr = AppWidgetManager.getInstance(this)
        val cn = ComponentName(this, ScheduleWidgetProvider::class.java)
        if (mgr.isRequestPinAppWidgetSupported) {
            val ok = mgr.requestPinAppWidget(cn, null, null)
            if (ok) {
                toast("Подтвердите добавление виджета на рабочем столе")
                return
            }
        }
        toast("Долгий тап по рабочему столу → Виджеты → «Расписание 4×2»", true)
    }

    private fun requestExact() {
        if (Build.VERSION.SDK_INT >= 31) {
            try {
                startActivity(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:$packageName")))
                return
            } catch (_: Exception) {
            }
        }
        openAppDetails()
    }

    private fun requestBattery() {
        try {
            startActivity(Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:$packageName")))
            return
        } catch (_: Exception) {
        }
        try {
            startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
            return
        } catch (_: Exception) {
        }
        openAppDetails()
    }

    private fun openAutostart() {
        val targets = listOf(
            ComponentName("com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity"),
            ComponentName("com.android.settings", "com.miui.permcenter.autostart.AutoStartManagementActivity"),
            ComponentName("com.miui.securitycenter", "com.miui.permcenter.permissions.PermissionsEditorActivity")
        )
        for (cn in targets) {
            try {
                startActivity(
                    Intent().setComponent(cn)
                        .putExtra("extra_pkgname", packageName)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                )
                toast("Включите автозапуск для «Расписание»")
                return
            } catch (_: Exception) {
            }
        }
        openAppDetails()
        toast("Настройки → Приложения → Расписание → Автозапуск", true)
    }

    private fun openAppDetails() {
        try {
            startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
        } catch (_: Exception) {
            toast("Откройте настройки приложения вручную", true)
        }
    }
}
EOF

# ---------------------------------------------------------------------------
# 11. README
# ---------------------------------------------------------------------------
cat > README.md <<'EOF'
# ScheduleWidget — расписание уроков 4×2 для HyperOS (POCO X8 Pro)

Чёрный виджет со скруглением 26dp: синий статус («ИДЁТ УРОК», «ПЕРЕМЕНА»,
«УРОКИ ЗАКОНЧИЛИСЬ»), крупный текущий предмет с иконкой ❚❚ / ▶, кольцо прогресса
(Canvas → Bitmap, белая галочка после уроков), время и название следующего урока,
день недели ПН–СБ, нумерованный список (пройденные зачёркнуты, текущий — синий)
и круглая кнопка ↻, листающая дни прямо на рабочем столе.

Kotlin 2.0.21 · AGP 8.7.2 · Gradle 8.10.2 · minSdk 26 · target/compileSdk 35 · без внешних зависимостей.

## Сборка через GitHub (проще всего)

```bash
cd ScheduleWidget
git init -b main
git add .
git commit -m "ScheduleWidget"
git remote add origin https://github.com/<ВАШ_АККАУНТ>/ScheduleWidget.git
git push -u origin main
EOF
