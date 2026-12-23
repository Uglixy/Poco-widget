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
                <action android:name="android.intent.action.DATE_CHANGED"/>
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
 android:minWidth="250dp" android:minHeight="120dp"
 android:minResizeWidth="110dp" android:minResizeHeight="110dp"
 android:targetCellWidth="4" android:targetCellHeight="2"
 android:updatePeriodMillis="1800000"
 android:initialLayout="@layout/widget_schedule"
 android:previewLayout="@layout/widget_schedule"
 android:previewImage="@drawable/widget_preview"
 android:resizeMode="horizontal|vertical"
 android:widgetCategory="home_screen"
 android:description="@string/widget_description"/>
EOF

cat > app/src/main/res/layout/widget_schedule.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android" android:id="@+id/root"
 android:layout_width="match_parent" android:layout_height="match_parent" android:orientation="horizontal"
 android:background="@drawable/widget_bg" android:padding="6dp" android:baselineAligned="false">
 <RelativeLayout android:layout_width="0dp" android:layout_height="match_parent" android:layout_weight="1">
  <LinearLayout android:id="@+id/status_row" android:layout_width="match_parent" android:layout_height="wrap_content"
   android:layout_alignParentTop="true" android:orientation="horizontal" android:gravity="center_vertical">
   <ImageView android:id="@+id/status_icon" android:layout_width="16dp" android:layout_height="16dp" android:src="@drawable/ic_status_book"/>
   <TextView android:id="@+id/status" android:layout_width="0dp" android:layout_height="wrap_content" android:layout_weight="1"
    android:layout_marginStart="5dp" android:text="ИДЁТ УРОК" android:textColor="#3D7BFF" android:textSize="10sp"
    android:textStyle="bold" android:letterSpacing="0.07" android:maxLines="1" android:ellipsize="end" android:includeFontPadding="false"/>
  </LinearLayout>
  <LinearLayout android:id="@+id/current_row" android:layout_width="match_parent" android:layout_height="wrap_content"
   android:layout_below="@id/status_row" android:layout_marginTop="4dp" android:orientation="horizontal" android:gravity="center_vertical">
   <FrameLayout android:layout_width="44dp" android:layout_height="44dp">
    <ImageView android:id="@+id/subject_halo" android:layout_width="44dp" android:layout_height="44dp" android:src="@drawable/subject_halo"/>
    <ImageView android:id="@+id/subject_icon" android:layout_width="40dp" android:layout_height="40dp" android:layout_gravity="center" android:src="@drawable/ic_graph"/>
   </FrameLayout>
   <TextView android:id="@+id/current" android:layout_width="0dp" android:layout_height="wrap_content" android:layout_weight="1"
    android:layout_marginStart="6dp" android:text="Алгебра" android:textColor="#FFFFFF" android:textSize="18sp"
    android:textStyle="bold" android:maxLines="2" android:ellipsize="end" android:includeFontPadding="false"/>
  </LinearLayout>
  <LinearLayout android:id="@+id/bottom_row" android:layout_width="match_parent" android:layout_height="wrap_content"
   android:layout_alignParentBottom="true" android:orientation="horizontal" android:gravity="center_vertical">
   <ImageView android:id="@+id/ring" android:layout_width="44dp" android:layout_height="44dp" android:src="@drawable/ring_placeholder"/>
   <LinearLayout android:layout_width="match_parent" android:layout_height="wrap_content" android:layout_marginStart="8dp" android:orientation="vertical">
    <TextView android:id="@+id/next_time" android:layout_width="match_parent" android:layout_height="wrap_content" android:text="09:25 – 10:10"
     android:textColor="#FFFFFF" android:textSize="13sp" android:textStyle="bold" android:maxLines="1" android:ellipsize="end" android:includeFontPadding="false"/>
    <TextView android:id="@+id/next_name" android:layout_width="match_parent" android:layout_height="wrap_content" android:layout_marginTop="2dp"
     android:text="Далее · Русский язык" android:textColor="#9AA4BB" android:textSize="11sp" android:maxLines="1" android:ellipsize="end" android:includeFontPadding="false"/>
   <Chronometer android:id="@+id/timer" android:layout_width="match_parent" android:layout_height="wrap_content" android:textColor="#4ADE9A" android:textSize="13sp" android:textStyle="bold" android:format="%s"/>
   </LinearLayout>
  </LinearLayout>
 </RelativeLayout>
 <RelativeLayout android:layout_width="0dp" android:layout_height="match_parent" android:layout_weight="0.78" android:layout_marginStart="12dp">
  <TextView android:id="@+id/day" android:layout_width="wrap_content" android:layout_height="wrap_content" android:layout_alignParentTop="true"
   android:layout_alignParentStart="true" android:text="ПН" android:textColor="#8B93A7" android:textSize="11sp" android:textStyle="bold" android:letterSpacing="0.12"/>
  <TextView android:id="@+id/btn_next_day" android:layout_width="22dp" android:layout_height="22dp" android:layout_alignParentTop="true"
   android:layout_alignParentEnd="true" android:background="@drawable/btn_circle" android:gravity="center" android:text="↻"
   android:textColor="#C9D2E3" android:textSize="12sp" android:textStyle="bold" android:contentDescription="@string/btn_day_desc"/>
  <LinearLayout android:id="@+id/lessons_container" android:layout_width="match_parent" android:layout_height="match_parent"
   android:layout_below="@id/day" android:layout_marginTop="3dp"
   android:orientation="vertical" android:gravity="top"/>
 </RelativeLayout>
</LinearLayout>
EOF
cat > app/src/main/res/layout/widget_lesson_row.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android" android:id="@+id/row_root"
 android:layout_width="match_parent" android:layout_height="0dp" android:layout_weight="1" android:minHeight="0dp"
 android:orientation="horizontal" android:gravity="center_vertical" android:background="@drawable/glass_panel"
 android:paddingStart="4dp" android:paddingEnd="4dp">
 <ImageView android:id="@+id/lesson_icon" android:layout_width="16dp" android:layout_height="16dp" android:layout_marginEnd="5dp" android:src="@drawable/ic_default"/>
 <LinearLayout android:layout_width="0dp" android:layout_height="wrap_content" android:layout_weight="1" android:orientation="vertical">
  <TextView android:id="@+id/lesson_name" android:layout_width="match_parent" android:layout_height="wrap_content"
   android:text="1. Алгебра" android:textColor="#C9D2E3" android:textSize="11sp" android:maxLines="1" android:ellipsize="end" android:includeFontPadding="false"/>
  <TextView android:id="@+id/lesson_meta" android:layout_width="match_parent" android:layout_height="wrap_content"
   android:text="08:30–09:15 · 203" android:textColor="#8FD8F5" android:textSize="11sp" android:maxLines="1" android:ellipsize="end" android:includeFontPadding="false"/>
 </LinearLayout>
</LinearLayout>
EOF
cat > app/src/main/res/layout/widget_schedule_compact.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android" android:id="@+id/root"
 android:layout_width="match_parent" android:layout_height="match_parent" android:orientation="vertical"
 android:background="@drawable/widget_bg" android:padding="6dp">
 <LinearLayout android:layout_width="match_parent" android:layout_height="wrap_content" android:orientation="horizontal" android:gravity="center_vertical">
  <ImageView android:id="@+id/status_icon" android:layout_width="16dp" android:layout_height="16dp" android:src="@drawable/ic_status_book"/>
  <TextView android:id="@+id/status" android:layout_width="0dp" android:layout_height="wrap_content" android:layout_weight="1"
   android:layout_marginStart="4dp" android:text="ИДЁТ УРОК" android:textColor="#3D7BFF" android:textSize="9sp"
   android:textStyle="bold" android:maxLines="1" android:ellipsize="end" android:includeFontPadding="false"/>
 </LinearLayout>
 <LinearLayout android:layout_width="match_parent" android:layout_height="0dp" android:layout_weight="1" android:orientation="horizontal" android:gravity="center_vertical">
  <FrameLayout android:layout_width="44dp" android:layout_height="44dp">
   <ImageView android:id="@+id/subject_halo" android:layout_width="44dp" android:layout_height="44dp" android:src="@drawable/subject_halo"/>
   <ImageView android:id="@+id/subject_icon" android:layout_width="40dp" android:layout_height="40dp" android:layout_gravity="center" android:src="@drawable/ic_graph"/>
  </FrameLayout>
  <TextView android:id="@+id/current" android:layout_width="0dp" android:layout_height="wrap_content" android:layout_weight="1"
   android:layout_marginStart="4dp" android:text="Англ. яз." android:textColor="#FFFFFF" android:textSize="15sp"
   android:textStyle="bold" android:maxLines="2" android:ellipsize="end" android:includeFontPadding="false"/>
 </LinearLayout>
 <LinearLayout android:layout_width="match_parent" android:layout_height="wrap_content" android:orientation="horizontal" android:gravity="center_vertical">
  <ImageView android:id="@+id/ring" android:layout_width="32dp" android:layout_height="32dp" android:src="@drawable/ring_placeholder"/>
  <LinearLayout android:layout_width="0dp" android:layout_height="wrap_content" android:layout_weight="1" android:layout_marginStart="6dp" android:orientation="vertical">
   <TextView android:id="@+id/next_time" android:layout_width="match_parent" android:layout_height="wrap_content" android:text="08:30 – 09:15"
    android:textColor="#FFFFFF" android:textSize="12sp" android:textStyle="bold" android:maxLines="1" android:ellipsize="end" android:includeFontPadding="false"/>
   <TextView android:id="@+id/next_name" android:layout_width="match_parent" android:layout_height="wrap_content" android:text="Первый урок"
    android:textColor="#9AA4BB" android:textSize="9sp" android:maxLines="1" android:ellipsize="end" android:includeFontPadding="false"/>
   <Chronometer android:id="@+id/timer" android:layout_width="match_parent" android:layout_height="wrap_content" android:textColor="#4ADE9A" android:textSize="12sp" android:textStyle="bold" android:format="%s"/>
  </LinearLayout>
 </LinearLayout>
</LinearLayout>
EOF

cat > app/src/main/res/drawable/subject_halo.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="oval">
 <gradient android:type="radial" android:gradientRadius="24dp" android:centerColor="#663D7BFF" android:endColor="#003D7BFF"/>
 <stroke android:width="1dp" android:color="#44FFFFFF"/>
</shape>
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

# Liquid Glass icons: 48x48 vectors, colored glass body and upper-left specular highlight.
write_icon() {
  local name="$1" color="$2" path="$3"
  cat > "app/src/main/res/drawable/${name}.xml" <<ICON
<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android" android:width="48dp" android:height="48dp" android:viewportWidth="48" android:viewportHeight="48">
 <path android:pathData="$path" android:fillColor="$color" android:strokeColor="#CCFFFFFF" android:strokeWidth="0.9" android:strokeLineJoin="round" android:strokeLineCap="round"/>
 <clip-path android:pathData="$path"/>
 <path android:pathData="M9,12 C15,5 25,5 32,10 C23,8 16,10 11,17 Z" android:fillColor="#66FFFFFF"/>
 <path android:pathData="M8,24 C8,15 15,8 24,8" android:strokeColor="#88FFFFFF" android:strokeWidth="1.1" android:fillColor="#00000000" android:strokeLineCap="round"/>
</vector>
ICON
}
write_icon ic_atom "#FF65C9FF" "M24,21 m-4,0 a4,4 0 1,0 8,0 a4,4 0 1,0 -8,0 M5,21 C9,8 39,8 43,21 C39,34 9,34 5,21 Z M10,8 C24,3 40,32 37,39 C23,44 7,15 10,8 Z"
write_icon ic_graph "#FF829DFF" "M7,40 L7,8 L11,8 L11,36 L42,36 L42,40 Z M13,31 L21,22 L27,27 L38,13 L41,16 L28,32 L21,27 L16,34 Z"
write_icon ic_cube "#FFB39BFF" "M24,4 L42,14 L42,34 L24,44 L6,34 L6,14 Z M24,9 L11,16 L24,23 L37,16 Z M10,20 L21,26 L21,39 L10,32 Z M27,26 L38,20 L38,32 L27,39 Z"
write_icon ic_triangle "#FF9FA8DA" "M24,6 L44,40 L4,40 Z M24,17 L14,35 L34,35 Z"
write_icon ic_pen "#FFFF9E9E" "M8,36 L30,8 Q34,4 39,9 Q43,13 39,17 L17,40 L7,42 Z M28,12 L37,21 M7,42 L10,31"
write_icon ic_column "#FFE6C07B" "M8,10 L40,10 L40,15 L8,15 Z M12,17 L17,17 L17,35 L12,35 Z M22,17 L27,17 L27,35 L22,35 Z M32,17 L37,17 L37,35 L32,35 Z M7,37 L41,37 L41,42 L7,42 Z M12,6 L36,6 L36,9 L12,9 Z"
write_icon ic_laptop "#FFA0B4FF" "M12,7 L36,7 Q40,7 40,11 L40,31 L8,31 L8,11 Q8,7 12,7 Z M12,11 L36,11 L36,27 L12,27 Z M4,34 L44,34 L40,41 L8,41 Z"
write_icon ic_cap "#FFB0BEC5" "M4,17 L24,7 L44,17 L24,27 Z M11,22 L11,32 Q24,42 37,32 L37,22 L24,29 Z M41,18 L41,33 L44,35 L44,18 Z"
write_icon ic_flask "#FF65DDB5" "M17,5 L31,5 L31,10 L28,10 L28,21 L40,37 Q42,42 35,42 L13,42 Q6,42 9,37 L20,21 L20,10 L17,10 Z M18,31 L13,38 L35,38 L30,31 Z"
write_icon ic_globe "#FF64C8E8" "M24,5 A19,19 0 1,0 24,43 A19,19 0 1,0 24,5 M24,7 C13,16 13,32 24,41 C35,32 35,16 24,7 M6,24 L42,24 M10,15 L38,15 M10,33 L38,33"
write_icon ic_ball "#FFFFB45C" "M24,5 A19,19 0 1,0 24,43 A19,19 0 1,0 24,5 M24,5 L17,18 L24,25 L37,21 L43,24 M17,18 L6,15 M24,25 L19,42 M24,25 L36,36"
write_icon ic_shield "#FF65D6A3" "M24,4 L41,10 L39,27 Q36,39 24,44 Q12,39 9,27 L7,10 Z M24,11 L14,15 L16,27 Q18,34 24,38 Q30,34 32,27 L34,15 Z"
write_icon ic_book_pen "#FFC59AFF" "M6,11 Q16,6 24,12 Q32,6 42,11 L42,38 Q32,33 24,40 Q16,33 6,38 Z M24,13 L24,38 M28,8 L36,4 L43,11 L35,17 L30,13 Z M31,18 L36,23 L23,35 L18,36 L20,30 Z"
write_icon ic_chat "#FF73B7FF" "M6,8 Q6,5 11,5 L37,5 Q42,5 42,10 L42,28 Q42,33 37,33 L22,33 L11,42 L13,33 L11,33 Q6,33 6,28 Z M13,14 L35,14 L35,18 L13,18 Z M13,22 L31,22 L31,26 L13,26 Z"
write_icon ic_letters "#FFFF8F9D" "M5,41 L16,8 L23,8 L34,41 L27,41 L24,31 L15,31 L12,41 Z M17,25 L22,25 L20,17 Z M30,12 L43,12 L43,17 L36,17 L36,24 L42,24 L42,29 L36,29 L36,36 L43,36 L43,41 L30,41 Z"
write_icon ic_hourglass "#FFE6B66C" "M9,5 L39,5 L39,11 Q39,19 29,24 Q39,29 39,37 L39,43 L9,43 L9,37 Q9,29 19,24 Q9,19 9,11 Z M15,11 Q15,17 24,22 Q33,17 33,11 Z M15,37 L33,37 Q33,31 24,26 Q15,31 15,37 Z"
write_icon ic_chip "#FF75D8E8" "M12,12 L36,12 L36,36 L12,36 Z M19,19 L29,19 L29,29 L19,29 Z M17,4 L17,12 M24,4 L24,12 M31,4 L31,12 M17,36 L17,44 M24,36 L24,44 M31,36 L31,44 M4,17 L12,17 M4,24 L12,24 M4,31 L12,31 M36,17 L44,17 M36,24 L44,24 M36,31 L44,31"
write_icon ic_leaf "#FF83D68B" "M42,6 C17,6 6,17 7,32 C8,43 21,44 30,35 C38,27 40,16 42,6 Z M11,38 C20,27 29,18 39,10 M20,29 L18,20 M27,23 L36,25"
write_icon ic_compass "#FF69CDBB" "M24,4 A20,20 0 1,0 24,44 A20,20 0 1,0 24,4 M24,9 L32,24 L24,39 L16,24 Z"
write_icon ic_people "#FFE3A0D4" "M17,21 A6,6 0 1,0 17,9 A6,6 0 1,0 17,21 M32,22 A5,5 0 1,0 32,12 A5,5 0 1,0 32,22 M4,41 Q4,25 17,25 Q30,25 30,41 Z M27,29 Q40,25 44,41 L33,41 Q33,33 27,29 Z"
write_icon ic_tools "#FFE7A96B" "M6,36 L23,19 L29,25 L12,42 Z M25,9 Q32,3 38,9 L32,15 L36,19 L42,13 Q45,23 35,26 L28,19 L22,25 L18,21 L24,14 Z"
write_icon ic_music "#FFB69AFF" "M27,7 L42,4 L42,30 Q42,38 33,39 Q26,39 26,33 Q26,28 37,26 L37,14 L27,16 Z M7,20 L22,17 L22,35 Q22,42 14,42 Q7,42 7,36 Q7,31 17,29 L17,24 L7,26 Z"
write_icon ic_default "#FF9BAAC5" "M8,8 L40,8 L40,40 L8,40 Z M14,15 L34,15 L34,19 L14,19 Z M14,23 L34,23 L34,27 L14,27 Z M14,31 L29,31 L29,35 L14,35 Z"
write_icon ic_moon "#FF9DABFF" "M33,5 C17,8 10,26 21,38 C28,46 40,39 43,30 C30,36 19,24 24,13 Q27,7 33,5 Z"
write_icon ic_sun "#FFFFD36A" "M24,11 A13,13 0 1,0 24,37 A13,13 0 1,0 24,11 M22,3 L26,3 L26,8 L22,8 Z M22,40 L26,40 L26,45 L22,45 Z M3,22 L8,22 L8,26 L3,26 Z M40,22 L45,22 L45,26 L40,26 Z M8,8 L11,5 L15,10 L12,13 Z M36,35 L41,39 L38,42 L34,38 Z"
write_icon ic_status_book "#FF7DAAFF" "M6,9 Q16,5 24,12 Q32,5 42,9 L42,39 Q32,34 24,41 Q16,34 6,39 Z M24,13 L24,38 M12,16 Q18,13 21,17 L21,20 Q17,17 12,20 Z"
write_icon ic_bolt "#FFFFCB68" "M29,3 L8,27 L21,27 L17,45 L41,16 L28,16 L33,3 Z"
write_icon ic_headphones "#FF9DBAFF" "M6,25 A18,18 0 0,1 42,25 L42,38 L34,38 L34,25 A10,10 0 0,0 14,25 L14,38 L6,38 Z M6,29 L15,29 L15,42 L11,42 Q6,42 6,37 Z M33,29 L42,29 L42,37 Q42,42 37,42 L33,42 Z"
write_icon ic_palm "#FF72D7B2" "M22,20 L27,20 L29,44 L23,44 Z M25,20 C12,18 7,12 8,6 C17,8 22,13 25,18 C24,10 29,4 36,3 C38,12 32,17 27,20 C35,14 42,14 45,19 C39,25 33,24 27,22 C32,28 31,33 27,35 C22,29 22,24 25,20 Z"

write_icon ic_book "#FFD7A6FF" "M6,10 Q15,6 24,12 Q33,6 42,10 L42,38 Q32,34 24,41 Q16,34 6,38 Z M24,13 L24,38"
write_icon ic_cup "#FFFFCB68" "M9,12 L35,12 L33,30 Q32,38 22,38 Q12,38 11,30 Z M35,16 L41,16 Q45,16 43,24 Q42,29 34,29 M16,5 L19,9 M25,4 L27,9"
write_icon ic_fireworks "#FFFFA86B" "M23,22 L25,4 L28,21 L43,11 L31,25 L46,31 L29,29 L35,45 L25,31 L13,44 L20,28 L3,26 L19,22 L10,7 Z M24,21 L24,29 L30,25 Z"
cp app/src/main/res/drawable/ic_atom.xml app/src/main/res/drawable/ic_subject_physics.xml
cp app/src/main/res/drawable/ic_graph.xml app/src/main/res/drawable/ic_subject_algebra.xml
cp app/src/main/res/drawable/ic_triangle.xml app/src/main/res/drawable/ic_subject_geometry.xml
cp app/src/main/res/drawable/ic_globe.xml app/src/main/res/drawable/ic_subject_english.xml
cp app/src/main/res/drawable/ic_flask.xml app/src/main/res/drawable/ic_subject_chemistry.xml
cp app/src/main/res/drawable/ic_ball.xml app/src/main/res/drawable/ic_subject_pe.xml
cp app/src/main/res/drawable/ic_shield.xml app/src/main/res/drawable/ic_subject_obzr.xml
cp app/src/main/res/drawable/ic_pen.xml app/src/main/res/drawable/ic_subject_russian.xml
cp app/src/main/res/drawable/ic_book.xml app/src/main/res/drawable/ic_subject_literature.xml
cp app/src/main/res/drawable/ic_column.xml app/src/main/res/drawable/ic_subject_history.xml
cp app/src/main/res/drawable/ic_leaf.xml app/src/main/res/drawable/ic_subject_biology.xml
cp app/src/main/res/drawable/ic_compass.xml app/src/main/res/drawable/ic_subject_geography.xml
cp app/src/main/res/drawable/ic_laptop.xml app/src/main/res/drawable/ic_subject_informatics.xml
cp app/src/main/res/drawable/ic_cap.xml app/src/main/res/drawable/ic_subject_other.xml
cp app/src/main/res/drawable/ic_moon.xml app/src/main/res/drawable/ic_status_moon.xml
cp app/src/main/res/drawable/ic_sun.xml app/src/main/res/drawable/ic_status_sun.xml
cp app/src/main/res/drawable/ic_cup.xml app/src/main/res/drawable/ic_status_break.xml
cp app/src/main/res/drawable/ic_palm.xml app/src/main/res/drawable/ic_status_dayoff.xml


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
    private fun keyDayBells(i: Int) = "bells_day_$i"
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

    /** Индивидуальные звонки дня; старое общее значение остаётся миграционным fallback. */
    fun bellsRaw(c: Context, day: Int): String =
        prefs(c).getString(keyDayBells(day), bellsRaw(c)) ?: bellsRaw(c)

    fun saveLessons(c: Context, day: Int, raw: String) {
        prefs(c).edit().putString(keyDay(day), raw.trim()).apply()
    }

    fun saveBells(c: Context, raw: String) {
        prefs(c).edit().putString(KEY_BELLS, raw.trim()).apply()
    }

    fun saveBells(c: Context, day: Int, raw: String) {
        prefs(c).edit().putString(keyDayBells(day), raw.trim()).apply()
    }

    /** -1 = автоматически «сегодня»; 0..5 = день, выбранный кнопкой на виджете. */
    fun override(c: Context): Int = prefs(c).getInt(KEY_OVERRIDE, -1)

    fun setOverride(c: Context, v: Int) {
        prefs(c).edit().putInt(KEY_OVERRIDE, v).apply()
    }

    data class LessonEntry(val subject: String, val room: String = "")

    /** Формат строки: Предмет или Предмет | кабинет. Старые строки полностью совместимы. */
    fun parseLessonEntries(raw: String): List<LessonEntry> = raw.lines()
        .map { it.trim().replace(Regex("^\\d+[.)]\\s*"), "") }
        .filter { it.isNotEmpty() }
        .map { line ->
            val parts = line.split("|", limit = 2)
            LessonEntry(parts[0].trim(), parts.getOrNull(1)?.trim().orEmpty())
        }
        .filter { it.subject.isNotBlank() }

    fun parseLessons(raw: String): List<String> = parseLessonEntries(raw).map { it.subject }
    fun lessons(c: Context, day: Int): List<String> = parseLessons(lessonsRaw(c, day))
    fun lessonEntries(c: Context, day: Int): List<LessonEntry> = parseLessonEntries(lessonsRaw(c, day))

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

    fun bells(c: Context, day: Int): List<Bell> =
        parseBells(bellsRaw(c, day)).ifEmpty { parseBells(DEFAULT_BELLS) }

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

    @Test
    fun parsesOptionalClassroomWithoutBreakingOldLessonRows() {
        val entries = ScheduleRepo.parseLessonEntries("Физика | 203\nАлгебра\nХимия | каб. 12")
        assertEquals("Физика", entries[0].subject)
        assertEquals("203", entries[0].room)
        assertEquals("", entries[1].room)
        assertEquals("каб. 12", entries[2].room)
    }
}
EOF

# ---------------------------------------------------------------------------
# 7. Kotlin: движок состояния (статус, прогресс, список со спанами)
# ---------------------------------------------------------------------------
cat > app/src/main/java/com/poco/schedulewidget/ScheduleEngine.kt <<'EOF'
package com.poco.schedulewidget

import android.content.Context
import java.time.LocalDate
import java.time.LocalTime
import kotlin.math.ceil

object Palette {
 val BLUE=0xFF3D7BFF.toInt(); val TRACK=0xFF1A2440.toInt(); val WHITE=0xFFFFFFFF.toInt()
 val TEXT=0xFFC9D2E3.toInt(); val GRAY=0xFF8B93A7.toInt(); val PAST=0xFF5A6376.toInt()
}
enum class RingMode { PROGRESS,DONE,PLAN,EMPTY }
data class LessonRow(val name:String,val icon:Int,val color:Int,val past:Boolean,val active:Boolean,
 val number:Int=1,val time:String="",val room:String="")
data class WidgetState(
 val dayIndex:Int,val dayLabel:String,val isAuto:Boolean,val isToday:Boolean,
 val status:String,val statusIcon:Int,val mainIcon:Int,val mainColor:Int,val main:String,
 val ringMode:RingMode,val ringProgress:Float,val ringCenter:String,val ringSub:String,
 val nextTime:String,val nextName:String,val list:List<LessonRow>,
 val countdownSeconds:Long?=null
)

object ScheduleEngine {
  fun compute(context:Context,now:LocalTime=LocalTime.now(),date:LocalDate=LocalDate.now()):WidgetState {
   val auto=ScheduleRepo.isAuto(context)
   fun dayIndex(d:LocalDate)=if(d.dayOfWeek.value==7) 0 else d.dayOfWeek.value-1
   fun rows(day:Int,active:Int=-1,past:Int=0):List<LessonRow> {
    val entries=ScheduleRepo.lessonEntries(context,day)
    val bells=ScheduleRepo.bells(context,day)
    return entries.mapIndexed { i,e ->
     val style=SubjectConfig.find(e.subject)
     val bell=bells.getOrNull(i)
     LessonRow(e.subject,style.icon,style.color,i<past,i==active,i+1,
      if(bell!=null) "${bell.startText}–${bell.endText}" else "",e.room)
    }
   }
   fun targetNext(from:LocalDate):LocalDate? =
    ScheduleStateResolver.nextSchoolDate(from,
     hasLessons={d->d.dayOfWeek.value!=7 && ScheduleRepo.lessons(context,dayIndex(d)).isNotEmpty()},
     isHoliday={d->SubjectConfig.isHoliday(d)})
   fun make(status:String,statusIcon:Int,target:LocalDate,main:String,ring:RingMode=RingMode.PLAN,
    progress:Float=0f,center:String="",sub:String="",time:String="—",next:String="",
    list:List<LessonRow> = rows(dayIndex(target)),todayFlag:Boolean=false,countdownSeconds:Long?=null):WidgetState {
    val d=dayIndex(target); val c=SubjectConfig.find(main)
    return WidgetState(d,ScheduleRepo.DAY_SHORT[d],auto,todayFlag,status,statusIcon,c.icon,c.color,main,
     ring,progress,center,sub,time,next,list,countdownSeconds)
   }
   if(!auto) {
    val d=ScheduleRepo.displayedDay(context); val target=date.with(java.time.temporal.TemporalAdjusters.previousOrSame(java.time.DayOfWeek.MONDAY)).plusDays(d.toLong())
    val ls=ScheduleRepo.lessons(context,d); val bells=ScheduleRepo.bells(context,d)
    val last=bells.getOrNull((ls.size-1).coerceAtLeast(0))
    return make(if(ls.isEmpty())"НЕТ РАСПИСАНИЯ" else "ПЛАН УРОКОВ",R.drawable.ic_status_book,target,
     ls.firstOrNull()?: "Заполнить расписание",
     if(ls.isEmpty())RingMode.EMPTY else RingMode.PLAN,1f,ls.size.toString(),"ур.",
     if(ls.isNotEmpty()&&bells.isNotEmpty())"${bells.first().startText} – ${last?.endText?:bells.first().endText}" else "Нет звонков",
     "Выбранный день",rows(d),false)
   }

   val today=dayIndex(date)
   val holiday=SubjectConfig.isHoliday(date)
   val isSunday=date.dayOfWeek.value==7
   if(isSunday||holiday) {
    val target=targetNext(date)
    if(target==null) return make("ВЫХОДНОЙ",R.drawable.ic_status_dayoff,date,"Нет ближайших уроков",RingMode.EMPTY)
    val d=dayIndex(target); val first=ScheduleRepo.lessonEntries(context,d).firstOrNull()
    val bell=ScheduleRepo.bells(context,d).firstOrNull()
    return make(if(holiday)"КАНИКУЛЫ" else "ВЫХОДНОЙ",R.drawable.ic_palm,target,
     first?.subject?:"Нет расписания",RingMode.DONE,time=bell?.startText?:"—",
     next="Следующий учебный день · ${ScheduleRepo.DAY_FULL[d]}",list=rows(d))
   }

   val entries=ScheduleRepo.lessonEntries(context,today)
   val bells=ScheduleRepo.bells(context,today)
   val timed=entries.mapIndexedNotNull { i,e ->
    val b=bells.getOrNull(i) ?: return@mapIndexedNotNull null
    TimedLesson(i+1,e.subject,b.start,b.end,e.room)
   }
   if(entries.isEmpty()) {
    val target=targetNext(date)
    return make("НЕТ РАСПИСАНИЯ",R.drawable.ic_default,target?:date,"Заполнить расписание",
     RingMode.EMPTY,time="—",next="Откройте настройки и добавьте уроки",list=emptyList(),todayFlag=true)
   }

   val resolved=ScheduleStateResolver.resolve(date.atTime(now),timed)
   val allRows=rows(today)
   fun countdown(seconds:Long?):String {
    if(seconds==null)return ""
    val mins=((seconds+59)/60).toInt()
    return if(mins>=60) "${mins/60}ч ${mins%60}м" else "$mins мин"
   }
   when(resolved.phase) {
    SchedulePhase.BEFORE -> {
     val first=entries.first()
     val firstBell=bells.firstOrNull()
     val night=resolved.isNight
     return make(if(night)"НОЧЬ" else "СКОРО УРОКИ",
      if(night) R.drawable.ic_status_moon else if(now.isBefore(LocalTime.of(10,30))) R.drawable.ic_cup else R.drawable.ic_status_sun,date,first.subject,
      RingMode.PROGRESS,0f,countdown(resolved.secondsToBoundary),"до первого урока",
      firstBell?.startText?:"—","Первый урок · ${first.subject}",allRows,todayFlag=true,countdownSeconds=resolved.secondsToBoundary)
    }
    SchedulePhase.LESSON -> {
     val lesson=resolved.mainLesson!!
     val idx=lesson.number-1
     val b=bells.getOrNull(idx)
     return make("СЕЙЧАС УРОК",R.drawable.ic_status_book,date,lesson.subject,
      RingMode.PROGRESS,resolved.progress,countdown(resolved.secondsToBoundary),"до конца урока",
      if(b!=null)"${b.startText} – ${b.endText}" else "—",
      "Урок ${lesson.number}",rows(today,idx,idx),todayFlag=true,countdownSeconds=resolved.secondsToBoundary)
    }
    SchedulePhase.BREAK -> {
     val lesson=resolved.mainLesson!!
     val idx=lesson.number-1
     val b=bells.getOrNull(idx)
     return make("ПЕРЕМЕНА",R.drawable.ic_bolt,date,lesson.subject,
      RingMode.PROGRESS,resolved.progress,countdown(resolved.secondsToBoundary),"до звонка",
      b?.let{"${it.startText} – ${it.endText}"}?:"—",
      "Следующий · ${lesson.subject}",rows(today,idx,idx),todayFlag=true,countdownSeconds=resolved.secondsToBoundary)
    }
    SchedulePhase.DONE -> {
     val target=targetNext(date)
     if(target==null) return make("УРОКИ ЗАКОНЧИЛИСЬ",if(date.dayOfWeek.value==5 && !now.isBefore(LocalTime.of(17,0))) R.drawable.ic_fireworks else R.drawable.ic_headphones,date,"Нет следующих уроков",RingMode.DONE)
     val d=dayIndex(target); val first=ScheduleRepo.lessonEntries(context,d).firstOrNull()
     val bell=ScheduleRepo.bells(context,d).firstOrNull()
     val label=if(target==date.plusDays(1))"ЗАВТРА" else ScheduleRepo.DAY_FULL[d].uppercase()
     val afterSchoolIcon=if(date.dayOfWeek.value==5 && !now.isBefore(LocalTime.of(17,0))) R.drawable.ic_palm else R.drawable.ic_headphones
     return make("ДАЛЬШЕ: $label",afterSchoolIcon,target,first?.subject?:"Нет расписания",
      RingMode.DONE,time=bell?.startText?:"—",next="Первый урок · ${first?.subject?: "не задан"}",
      list=rows(d))
    }
    SchedulePhase.DAYOFF,SchedulePhase.EMPTY -> {
     val target=targetNext(date)
     return make("НЕТ РАСПИСАНИЯ",R.drawable.ic_default,target?:date,"Заполнить расписание",
      RingMode.EMPTY,time="—",next="Добавьте уроки в настройках",list=emptyList(),todayFlag=true)
    }
   }
  }
}
EOF

cat > app/src/main/java/com/poco/schedulewidget/SubjectConfig.kt <<'EOF'
package com.poco.schedulewidget

import java.time.LocalDate

data class SubjectStyle(val name:String,val aliases:List<String>,val icon:Int,val color:Int)

object SubjectConfig {
 val subjects=listOf(
  SubjectStyle("Физика",listOf("физика"),R.drawable.ic_subject_physics,0xFF6EC6FF.toInt()),
  SubjectStyle("Алгебра",listOf("алгебра"),R.drawable.ic_subject_algebra,0xFF8C9EFF.toInt()),
  SubjectStyle("Геометрия",listOf("геометрия"),R.drawable.ic_subject_geometry,0xFF9FA8DA.toInt()),
  SubjectStyle("Химия",listOf("химия"),R.drawable.ic_subject_chemistry,0xFF7FE0B8.toInt()),
  SubjectStyle("Английский язык",listOf("английский","англ. язык","английский яз."),R.drawable.ic_subject_english,0xFF7FD1E8.toInt()),
  SubjectStyle("Физкультура",listOf("физкультура","физическая культура","физ-ра"),R.drawable.ic_subject_pe,0xFFFFB866.toInt()),
  SubjectStyle("ОБЗР",listOf("обзр","основы безопасности и защиты родины"),R.drawable.ic_subject_obzr,0xFF7EDC9A.toInt()),
  SubjectStyle("Литература",listOf("литература"),R.drawable.ic_subject_literature,0xFFD7A6FF.toInt()),
  SubjectStyle("Разговоры о важном",listOf("разговоры о важном","ров"),R.drawable.ic_chat,0xFF73B7FF.toInt()),
  SubjectStyle("Русский язык",listOf("русский","русский язык","рус. язык"),R.drawable.ic_subject_russian,0xFFFF9E9E.toInt()),
  SubjectStyle("История",listOf("история"),R.drawable.ic_subject_history,0xFFE6C07B.toInt()),
  SubjectStyle("Информатика",listOf("информатика"),R.drawable.ic_subject_informatics,0xFFA0B4FF.toInt()),
  SubjectStyle("Биология",listOf("биология"),R.drawable.ic_subject_biology,0xFF9BE37A.toInt()),
  SubjectStyle("География",listOf("география"),R.drawable.ic_subject_geography,0xFF6FD6C8.toInt()),
  SubjectStyle("Обществознание",listOf("обществознание","общество"),R.drawable.ic_people,0xFFE3A0D4.toInt()),
  SubjectStyle("Технология",listOf("технология","труд"),R.drawable.ic_tools,0xFFE7A96B.toInt()),
  SubjectStyle("Музыка",listOf("музыка"),R.drawable.ic_music,0xFFB69AFF.toInt())
 )
 // ISO-диапазоны: "2026-12-28" to "2027-01-10". Заполни датами своих каникул.
 val holidayRanges:List<Pair<String,String>> = emptyList()
 private val fallback=SubjectStyle("Предмет",emptyList(),R.drawable.ic_subject_other,0xFFB0BEC5.toInt())
 private fun norm(s:String)=s.lowercase().replace("ё","е").replace(Regex("[^а-яa-z0-9]+")," ").trim()
 fun find(name:String):SubjectStyle { val n=norm(name); return subjects.firstOrNull { norm(it.name)==n || it.aliases.any { a->norm(a)==n } } ?: fallback }
 fun shortName(name:String):String=when(norm(name)) {
  "английский язык","английский","английский яз"->"Англ. яз."
  "разговоры о важном"->"Разг. о важном"
  "обществознание","общество"->"Общество"
  "физкультура","физическая культура","физ ра"->"Физ-ра"
  "русский язык"->"Рус. язык"
  "информатика"->"Информ."
  "география"->"Геогр."
  "технология"->"Технолог."
  else->name
 }
 fun isHoliday(d:LocalDate)=holidayRanges.any { (a,b)->runCatching { !d.isBefore(LocalDate.parse(a)) && !d.isAfter(LocalDate.parse(b)) }.getOrDefault(false) }
 fun nextSchoolDate(start:LocalDate):LocalDate { var d=start; repeat(370) { if(d.dayOfWeek.value!=7 && !isHoliday(d)) return d; d=d.plusDays(1) }; return start }
}
EOF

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
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews

object WidgetRenderer {
 private val FLAGS=PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
 fun build(context:Context,state:WidgetState,compact:Boolean=false,layoutOverride:Int?=null):RemoteViews {
  val layout=layoutOverride ?: if(compact)R.layout.widget_schedule_compact else R.layout.widget_schedule
  val showList=!compact || layout==R.layout.widget_schedule_tall || layout==R.layout.widget_schedule_large
  val rv=RemoteViews(context.packageName,layout)
  val style=WidgetSettings.style(context)
  rv.setInt(R.id.root,"setBackgroundResource",WidgetSettings.background(context,style))
  val defaultStatusColor=when(style) { WidgetSettings.BLUE_GLASS -> 0xFFB8E5FF.toInt(); WidgetSettings.WARM -> 0xFFFFE9B8.toInt(); else -> 0xFF4FC3F7.toInt() }
  val selectedAccent=WidgetSettings.accent(context)
  val statusColor=when(selectedAccent) { WidgetSettings.AUTO_SUBJECT -> state.mainColor; -2 -> defaultStatusColor; else -> selectedAccent }
  rv.setTextColor(R.id.status,statusColor)
  rv.setTextViewText(R.id.status,state.status)
  rv.setImageViewResource(R.id.status_icon,state.statusIcon)
  rv.setImageViewResource(R.id.subject_icon,state.mainIcon)
  rv.setImageViewResource(R.id.subject_halo,R.drawable.subject_halo)
  rv.setInt(R.id.subject_halo,"setColorFilter",state.mainColor)
  rv.setTextViewText(R.id.current,SubjectConfig.shortName(state.main))
  rv.setTextViewText(R.id.next_time,state.nextTime)
  rv.setTextViewText(R.id.next_name,state.nextName)
  if(state.countdownSeconds!=null) {
   val base=SystemClock.elapsedRealtime()+state.countdownSeconds.coerceAtLeast(0L)*1000L
   rv.setChronometer(R.id.timer,base,null,true)
   rv.setChronometerCountDown(R.id.timer,true)
   rv.setViewVisibility(R.id.timer,View.VISIBLE)
  } else rv.setViewVisibility(R.id.timer,View.GONE)
  rv.setImageViewBitmap(R.id.ring,ringBitmap(context,state))
  rv.setViewVisibility(R.id.ring,if(state.ringMode==RingMode.PROGRESS)View.VISIBLE else View.GONE)
  if(showList) {
   rv.setTextViewText(R.id.day,if(state.isAuto)state.dayLabel else state.dayLabel+" ↺")
   rv.setTextColor(R.id.day,if(state.isAuto)Palette.GRAY else Palette.BLUE)
   rv.removeAllViews(R.id.lessons_container)
   val compactColumn = layout==R.layout.widget_schedule || layout==R.layout.widget_schedule_tall
   val selectedIndex = state.list.indexOfFirst { it.active }
   val startIndex = if(selectedIndex>=0) selectedIndex+1 else if(state.list.isNotEmpty()) 1 else 0
   val visibleRows = if(compactColumn) state.list.drop(startIndex).take(if(layout==R.layout.widget_schedule)3 else 5)
                     else state.list.take(9)
   val rowsToRender = if(compactColumn && visibleRows.isEmpty())
    listOf(LessonRow("Следующих уроков нет",R.drawable.ic_default,Palette.GRAY,false,false))
    else visibleRows
   rowsToRender.forEachIndexed { i,item ->
    val row=RemoteViews(context.packageName,R.layout.widget_lesson_row)
    row.setImageViewResource(R.id.lesson_icon,item.icon)
    row.setTextViewText(R.id.lesson_name,"${item.number}. ${SubjectConfig.shortName(item.name)}")
    val meta=listOf(item.time,item.room.takeIf { it.isNotBlank() }?.let { "каб. $it" }.orEmpty()).filter { it.isNotBlank() }.joinToString(" · ")
    row.setTextViewText(R.id.lesson_meta,meta)
    row.setViewVisibility(R.id.lesson_meta,if(meta.isEmpty())View.GONE else View.VISIBLE)
    if(item.active) row.setInt(R.id.row_root,"setBackgroundResource",R.drawable.glass_panel_active)
    if(item.past) row.setFloat(R.id.row_root,"setAlpha",0.45f)
    row.setTextColor(R.id.lesson_name,if(item.active)item.color else if(item.past)Palette.PAST else Palette.TEXT)
    if(item.past)row.setInt(R.id.lesson_name,"setPaintFlags",Paint.STRIKE_THRU_TEXT_FLAG)
    rv.addView(R.id.lessons_container,row)
   }
   rv.setOnClickPendingIntent(R.id.btn_next_day,PendingIntent.getBroadcast(context,11,
    Intent(context,ScheduleWidgetProvider::class.java).setAction(ScheduleWidgetProvider.ACTION_CYCLE),FLAGS))
   rv.setOnClickPendingIntent(R.id.day,PendingIntent.getBroadcast(context,12,
    Intent(context,ScheduleWidgetProvider::class.java).setAction(ScheduleWidgetProvider.ACTION_RESET),FLAGS))
  }
  rv.setOnClickPendingIntent(R.id.root,PendingIntent.getActivity(context,10,
   Intent(context,MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),FLAGS))
  return rv
 }

 fun ringBitmap(context:Context,state:WidgetState):Bitmap {
  val d=context.resources.displayMetrics.density; val size=(44*d).toInt().coerceAtLeast(64)
  val bmp=Bitmap.createBitmap(size,size,Bitmap.Config.ARGB_8888); val c=Canvas(bmp)
  val stroke=4.2f*d; val inset=stroke/2+d; val oval=RectF(inset,inset,size-inset,size-inset)
  val p=Paint(Paint.ANTI_ALIAS_FLAG).apply { style=Paint.Style.STROKE;strokeWidth=stroke;strokeCap=Paint.Cap.ROUND;color=Palette.TRACK }
  c.drawArc(oval,0f,360f,false,p)
  when(state.ringMode) {
   RingMode.DONE,RingMode.PLAN -> { }
   RingMode.PROGRESS->{p.color=WidgetSettings.resolvedAccent(context,state.mainColor);c.drawArc(oval,-90f,state.ringProgress.coerceIn(0f,1f)*360f,false,p);center(c,size,d,state.ringCenter,state.ringSub,Palette.WHITE)}
   RingMode.EMPTY->center(c,size,d,state.ringCenter,state.ringSub,Palette.GRAY)
  }
  return bmp
 }
 private fun center(c:Canvas,size:Int,d:Float,t:String,s:String,color:Int) {
  if(t.isEmpty())return
  val p=Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color=color;textSize=12.5f*d;typeface=Typeface.DEFAULT_BOLD;textAlign=Paint.Align.CENTER }
  c.drawText(t,size/2f,size/2f+p.textSize*.35f,p)
  if(s.isNotEmpty()){p.textSize=6.5f*d;p.color=Palette.GRAY;c.drawText(s,size/2f,size/2f+10*d,p)}
 }
}
EOF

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
import android.util.SizeF

class ScheduleWidgetProvider:AppWidgetProvider() {
 override fun onUpdate(context:Context,manager:AppWidgetManager,ids:IntArray)=updateAll(context)
 override fun onReceive(context:Context,intent:Intent) {
  when(intent.action) {
   ACTION_CYCLE->{
    val next=(ScheduleRepo.displayedDay(context)+1)%6
    val today=ScheduleRepo.todayIndex();val autoDay=if(today==6)0 else today
    ScheduleRepo.setOverride(context,if(next==autoDay)-1 else next);updateAll(context)
   }
   ACTION_RESET->{ScheduleRepo.setOverride(context,-1);updateAll(context)}
   ACTION_TICK,Intent.ACTION_BOOT_COMPLETED,"android.intent.action.QUICKBOOT_POWERON",
   "com.htc.intent.action.QUICKBOOT_POWERON",Intent.ACTION_TIME_CHANGED,Intent.ACTION_TIMEZONE_CHANGED,
   Intent.ACTION_DATE_CHANGED,AppWidgetManager.ACTION_APPWIDGET_UPDATE->updateAll(context)
   else->super.onReceive(context,intent)
  }
 }
 override fun onEnabled(context:Context){scheduleTick(context)}
 override fun onDisabled(context:Context){cancelTick(context)}
 override fun onAppWidgetOptionsChanged(context:Context,manager:AppWidgetManager,id:Int,newOptions:Bundle?){updateAll(context)}

 companion object {
  const val ACTION_TICK="com.poco.schedulewidget.TICK"
  const val ACTION_CYCLE="com.poco.schedulewidget.CYCLE_DAY"
  const val ACTION_RESET="com.poco.schedulewidget.RESET_DAY"
  const val ACTION_PREVIEW="com.poco.schedulewidget.PREVIEW_CHANGED"

  fun updateAll(context:Context) {
   val manager=AppWidgetManager.getInstance(context)
   val ids=manager.getAppWidgetIds(ComponentName(context,ScheduleWidgetProvider::class.java))
   ids.forEach { id ->
    val state=ScheduleEngine.compute(context)
    if(Build.VERSION.SDK_INT>=31) {
     val variants=mapOf(
      SizeF(249f,249f) to WidgetRenderer.build(context,state,true,R.layout.widget_schedule_compact),
      SizeF(249f,250f) to WidgetRenderer.build(context,state,false,R.layout.widget_schedule_tall),
      SizeF(250f,249f) to WidgetRenderer.build(context,state,false,R.layout.widget_schedule),
      SizeF(250f,250f) to WidgetRenderer.build(context,state,false,R.layout.widget_schedule_large)
     ).toMutableMap()
     manager.updateAppWidget(id,android.widget.RemoteViews(variants))
    } else {
     val opts=manager.getAppWidgetOptions(id)
     val w=opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)
     val h=opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT)
     val layout=when { w<250 && h<250 -> R.layout.widget_schedule_compact
                      w<250 && h>=250 -> R.layout.widget_schedule_tall
                      w>=250 && h<250 -> R.layout.widget_schedule
                      else -> R.layout.widget_schedule_large }
     manager.updateAppWidget(id,WidgetRenderer.build(context,state,layout==R.layout.widget_schedule_compact,layout))
    }
   }
   if(ids.isNotEmpty())scheduleTick(context) else cancelTick(context)
   context.sendBroadcast(Intent(ACTION_PREVIEW).setPackage(context.packageName))
  }

  // Тик раз в минуту; Doze и HyperOS могут задерживать alarm даже при allowWhileIdle.
  fun scheduleTick(context:Context) {
   val am=context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
   val pi=tickIntent(context)
   val at=(System.currentTimeMillis()/60_000L+1)*60_000L+300L
   val exact=if(Build.VERSION.SDK_INT>=31)am.canScheduleExactAlarms() else true
   try {
    if(exact)am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,at,pi)
    else am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,at,pi)
   } catch(_:SecurityException) { runCatching { am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,at,pi) } }
  }
  fun cancelTick(context:Context) {
   val am=context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
   am.cancel(tickIntent(context))
  }
  private fun tickIntent(context:Context)=PendingIntent.getBroadcast(context,100,
   Intent(context,ScheduleWidgetProvider::class.java).setAction(ACTION_TICK),
   PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
 }
}
EOF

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
    private val editedBells = arrayOfNulls<String>(6)
    private var selectedDay = 0
    private var previewMode = 1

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
        val t = ScheduleRepo.todayIndex()
        selectedDay = if (t in 0..5) t else 0
        for (i in 0..5) editedBells[i] = ScheduleRepo.bellsRaw(this@MainActivity,i)
        bellsDraft = editedBells[selectedDay] ?: ScheduleRepo.bellsRaw(this,selectedDay)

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
        val previewModes = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        listOf("S · 2×2","M · 4×2","L · 4×4").forEachIndexed { index,label ->
            previewModes.addView(btn(label,index==previewMode,true) {
                previewMode=index
                val height=when(index){0->112;1->150;else->220}
                previewBox.layoutParams=FrameLayout.LayoutParams(MP,dp(height))
                refreshPreview()
            },lp(0,WC,1f).apply { if(index<2) marginEnd=dp(6) })
        }
        content.addView(previewModes,lp().apply { topMargin=dp(8) })
        content.addView(
            tv("Так виджет выглядит на рабочем столе — кнопки внутри предпросмотра работают по-настоящему.", 11.5f, C_DIM).apply {
                setPadding(dp(4), dp(8), dp(4), 0)
                setLineSpacing(dpf(2f), 1f)
            }
        )

        // Оформление виджета: выбор сохраняется локально и сразу применяется.
        val styleCard = card()
        styleCard.addView(sectionHeader("СТИЛЬ ВИДЖЕТА"))
        val styleRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL }
        listOf("Тёмный", "Синее стекло", "Тёплый").forEachIndexed { index, caption ->
            styleRow.addView(btn(caption, WidgetSettings.style(this@MainActivity)==index, true) {
                WidgetSettings.setStyle(this@MainActivity,index)
                ScheduleWidgetProvider.updateAll(this@MainActivity)
                refreshPreview()
                toast("Стиль «$caption» применён")
            }, lp(0,WC,1f).apply { if(index<2) marginEnd=dp(6) })
        }
        styleCard.addView(styleRow,lp().apply { topMargin=dp(10) })
        styleCard.addView(tv("Прозрачность стекла",12f,Color.WHITE,true).apply { setPadding(0,dp(14),0,dp(4)) })
        val opacityBar = android.widget.SeekBar(this).apply {
            max=100
            progress=WidgetSettings.opacity(this@MainActivity)
            setOnSeekBarChangeListener(object:android.widget.SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(bar:android.widget.SeekBar?,value:Int,fromUser:Boolean) {}
                override fun onStartTrackingTouch(bar:android.widget.SeekBar?) {}
                override fun onStopTrackingTouch(bar:android.widget.SeekBar?) {
                    WidgetSettings.setOpacity(this@MainActivity,bar?.progress?:85)
                    ScheduleWidgetProvider.updateAll(this@MainActivity); refreshPreview()
                }
            })
        }
        styleCard.addView(opacityBar,lp())
        styleCard.addView(tv("Яркость блика",12f,Color.WHITE,true).apply { setPadding(0,dp(10),0,dp(4)) })
        val highlightBar = android.widget.SeekBar(this).apply {
            max=100
            progress=WidgetSettings.highlight(this@MainActivity)
            setOnSeekBarChangeListener(object:android.widget.SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(bar:android.widget.SeekBar?,value:Int,fromUser:Boolean) {}
                override fun onStartTrackingTouch(bar:android.widget.SeekBar?) {}
                override fun onStopTrackingTouch(bar:android.widget.SeekBar?) {
                    WidgetSettings.setHighlight(this@MainActivity,bar?.progress?:70)
                    ScheduleWidgetProvider.updateAll(this@MainActivity); refreshPreview()
                }
            })
        }
        styleCard.addView(highlightBar,lp())
        styleCard.addView(tv("Стиль, прозрачность и блик сохраняются отдельно от расписания.",11f,C_DIM).apply {
            setPadding(0,dp(8),0,0)
        })
        content.addView(styleCard,lp().apply { topMargin=dp(14) })

        val accentCard=card()
        accentCard.addView(sectionHeader("ЦВЕТ АКЦЕНТА"))
        val accentColors=listOf(0xFF4FC3F7.toInt(),0xFF4ADE9A.toInt(),0xFF8C9EFF.toInt(),0xFFFFB866.toInt(),
            0xFFD7A6FF.toInt(),0xFFFF9E9E.toInt(),0xFF6FD6C8.toInt(),0xFFFFE9B8.toInt())
        val accentGrid=LinearLayout(this).apply { orientation=LinearLayout.VERTICAL }
        accentColors.chunked(4).forEach { group ->
            val line=LinearLayout(this).apply { orientation=LinearLayout.HORIZONTAL }
            group.forEach { color ->
                val dot=tv("●",24f,color,true).apply {
                    gravity=Gravity.CENTER
                    setOnClickListener {
                        WidgetSettings.setAccent(this@MainActivity,color)
                        ScheduleWidgetProvider.updateAll(this@MainActivity); refreshPreview()
                    }
                }
                line.addView(dot,lp(0,dp(42),1f))
            }
            accentGrid.addView(line,lp())
        }
        accentCard.addView(accentGrid,lp().apply { topMargin=dp(8) })
        val accentActions=LinearLayout(this).apply { orientation=LinearLayout.HORIZONTAL }
        accentActions.addView(btn("По предмету",false,true) {
            WidgetSettings.setAccent(this@MainActivity,WidgetSettings.AUTO_SUBJECT)
            ScheduleWidgetProvider.updateAll(this@MainActivity); refreshPreview()
        },lp(0,WC,1f).apply { marginEnd=dp(8) })
        accentActions.addView(btn("Свой цвет HEX",false,true) {
            val field=EditText(this@MainActivity).apply { setSingleLine(); setText("#4FC3F7"); hint="#RRGGBB" }
            android.app.AlertDialog.Builder(this@MainActivity).setTitle("Цвет акцента")
                .setView(field).setPositiveButton("Применить") { _,_ ->
                    runCatching { WidgetSettings.setAccent(this@MainActivity,Color.parseColor(field.text.toString().trim())) }
                        .onSuccess { ScheduleWidgetProvider.updateAll(this@MainActivity); refreshPreview() }
                        .onFailure { toast("Неверный цвет. Пример: #4FC3F7") }
                }.setNegativeButton("Отмена",null).show()
        },lp(0,WC,1f))
        accentCard.addView(accentActions,lp().apply { topMargin=dp(8) })
        content.addView(accentCard,lp().apply { topMargin=dp(14) })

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
                    bellsDraft = editedBells[i] ?: ScheduleRepo.bellsRaw(this@MainActivity,i)
                    bellsEdit.setText(bellsDraft)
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
            tv("Каждый урок — с новой строки. Кабинет можно указать после вертикальной черты: Физика | 203. Номера проставятся сами.", 11f, C_DIM).apply {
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
                editedBells[selectedDay] = it
                updateValidation()
                updateDirty()
            })
        }
        bellsCard.addView(bellsEdit, lp().apply { topMargin = dp(12) })
        bellsStatus = tv("", 12f, C_GREEN).apply { setLineSpacing(dpf(3f), 1f) }
        bellsCard.addView(bellsStatus, lp().apply { topMargin = dp(10) })
        bellsCard.addView(
            tv("Формат: 08:30-09:15 · один звонок на строку · отдельный график для каждого дня.", 11f, C_DIM).apply {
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
        for (i in 0..5) {
            if ((editedBells[i] ?: ScheduleRepo.bellsRaw(this@MainActivity,i)).trim() != ScheduleRepo.bellsRaw(this@MainActivity,i).trim()) return true
        }
        return false
    }

    private fun updateDirty() {
        saveBtn.text = if (isDirty()) "Сохранить изменения" else "Сохранить расписание"
    }

    private fun save() {
        for (i in 0..5) {
            ScheduleRepo.saveLessons(this, i, edited[i] ?: "")
            ScheduleRepo.saveBells(this, i, editedBells[i] ?: ScheduleRepo.bellsRaw(this@MainActivity,i))
        }
        ScheduleWidgetProvider.updateAll(this)
        refreshPreview()
        updateDirty()
        updateValidation()
        toast("Сохранено — виджет обновлён ✓")
    }

    private fun loadExample() {
        for (i in 0..5) edited[i] = ScheduleRepo.DEFAULT_LESSONS[i]
        bellsDraft = ScheduleRepo.DEFAULT_BELLS
        for (i in 0..5) editedBells[i] = ScheduleRepo.DEFAULT_BELLS
        bellsEdit.setText(bellsDraft)
        lessonsEdit.setText(edited[selectedDay] ?: "")
        bellsEdit.setText(bellsDraft)
        updateDayHeader()
        updateValidation()
        updateDirty()
        toast("Пример загружен — нажмите «Сохранить»")
    }

    private fun refreshPreview() {
        val state = ScheduleEngine.compute(this)
        val layout=when(previewMode) {
            0 -> R.layout.widget_schedule_compact
            2 -> R.layout.widget_schedule_large
            else -> R.layout.widget_schedule
        }
        val rv = WidgetRenderer.build(this, state, previewMode==0, layout)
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
# 10a. Новая чистая модель состояний (без Android-зависимостей)
# ---------------------------------------------------------------------------
cat > app/src/main/java/com/poco/schedulewidget/ScheduleStateResolver.kt <<'EOF'
package com.poco.schedulewidget

import java.time.LocalDate
import java.time.LocalDateTime
import java.time.LocalTime

data class TimedLesson(
    val number: Int,
    val subject: String,
    val startMinute: Int,
    val endMinute: Int,
    val room: String = ""
) {
    init {
        require(number > 0)
        require(subject.isNotBlank())
        require(startMinute in 0 until 1440)
        require(endMinute in 1..1440 && endMinute > startMinute)
    }
}

enum class SchedulePhase { LESSON, BREAK, BEFORE, DONE, DAYOFF, EMPTY }

data class ScheduleResolution(
    val phase: SchedulePhase,
    val date: LocalDate,
    val mainLesson: TimedLesson? = null,
    val nextLesson: TimedLesson? = null,
    val secondsToBoundary: Long? = null,
    val progress: Float = 0f,
    val isNight: Boolean = false
)

object ScheduleStateResolver {
    fun resolve(
        now: LocalDateTime,
        lessons: List<TimedLesson>,
        isDayOff: Boolean = false
    ): ScheduleResolution {
        val date = now.toLocalDate()
        val minute = now.hour * 60 + now.minute
        val second = now.second
        val night = now.toLocalTime().isBefore(LocalTime.of(5, 0))

        if (isDayOff) return ScheduleResolution(SchedulePhase.DAYOFF, date, isNight = night)
        val sorted = lessons.sortedBy { it.startMinute }
        if (sorted.isEmpty()) return ScheduleResolution(SchedulePhase.EMPTY, date, isNight = night)

        val first = sorted.first()
        if (minute < first.startMinute) {
            val left = (first.startMinute - minute) * 60L - second
            return ScheduleResolution(
                SchedulePhase.BEFORE, date, first, first,
                left.coerceAtLeast(0), 0f, night
            )
        }

        sorted.forEachIndexed { index, lesson ->
            if (minute >= lesson.startMinute && minute < lesson.endMinute) {
                val duration = (lesson.endMinute - lesson.startMinute) * 60f
                val elapsed = (minute - lesson.startMinute) * 60f + second
                val left = (lesson.endMinute - minute) * 60L - second
                return ScheduleResolution(
                    SchedulePhase.LESSON, date, lesson, sorted.getOrNull(index + 1),
                    left.coerceAtLeast(0), (elapsed / duration).coerceIn(0f, 1f), night
                )
            }
            val next = sorted.getOrNull(index + 1)
            if (next != null && minute >= lesson.endMinute && minute < next.startMinute) {
                val duration = (next.startMinute - lesson.endMinute) * 60f
                val elapsed = (minute - lesson.endMinute) * 60f + second
                val left = (next.startMinute - minute) * 60L - second
                return ScheduleResolution(
                    SchedulePhase.BREAK, date, next, next,
                    left.coerceAtLeast(0), (elapsed / duration).coerceIn(0f, 1f), night
                )
            }
        }

        val last = sorted.last()
        return ScheduleResolution(SchedulePhase.DONE, date, last, secondsToBoundary = null, isNight = night)
    }

    fun nextSchoolDate(
        from: LocalDate,
        hasLessons: (LocalDate) -> Boolean,
        isHoliday: (LocalDate) -> Boolean = { false }
    ): LocalDate? {
        for (offset in 1..7) {
            val candidate = from.plusDays(offset.toLong())
            if (candidate.dayOfWeek.value != 7 && !isHoliday(candidate) && hasLessons(candidate)) {
                return candidate
            }
        }
        return null
    }
}
EOF

cat > app/src/test/java/com/poco/schedulewidget/ScheduleStateResolverTest.kt <<'EOF'
package com.poco.schedulewidget

import org.junit.Assert.*
import org.junit.Test
import java.time.LocalDate
import java.time.LocalDateTime

class ScheduleStateResolverTest {
    private val day = LocalDate.of(2026, 12, 24)
    private val lessons = listOf(
        TimedLesson(1, "Физика", 510, 550, "203"),
        TimedLesson(2, "Алгебра", 560, 600)
    )

    @Test fun exactStartIsLesson() {
        val r = ScheduleStateResolver.resolve(day.atTime(8, 30), lessons)
        assertEquals(SchedulePhase.LESSON, r.phase)
        assertEquals("Физика", r.mainLesson?.subject)
        assertEquals(40L * 60L, r.secondsToBoundary)
    }

    @Test fun exactEndIsBreak() {
        val r = ScheduleStateResolver.resolve(day.atTime(9, 10), lessons)
        assertEquals(SchedulePhase.BREAK, r.phase)
        assertEquals("Алгебра", r.mainLesson?.subject)
    }

    @Test fun exactNextStartIsLesson() {
        val r = ScheduleStateResolver.resolve(day.atTime(9, 20), lessons)
        assertEquals(SchedulePhase.LESSON, r.phase)
        assertEquals("Алгебра", r.mainLesson?.subject)
    }

    @Test fun nightStillShowsBeforeFirstLessonAndCountdown() {
        val r = ScheduleStateResolver.resolve(day.atTime(2, 20), lessons)
        assertEquals(SchedulePhase.BEFORE, r.phase)
        assertTrue(r.isNight)
        assertEquals(6L * 3600L + 10L * 60L, r.secondsToBoundary)
    }

    @Test fun emptyDayIsEmpty() {
        assertEquals(SchedulePhase.EMPTY, ScheduleStateResolver.resolve(day.atTime(10, 0), emptyList()).phase)
    }

    @Test fun dayOffHasPriorityOverEmpty() {
        assertEquals(SchedulePhase.DAYOFF, ScheduleStateResolver.resolve(day.atTime(10, 0), emptyList(), true).phase)
    }

    @Test fun oneLessonTransitionsFromBeforeToDone() {
        val only = listOf(TimedLesson(1, "Химия", 510, 550))
        assertEquals(SchedulePhase.BEFORE, ScheduleStateResolver.resolve(day.atTime(8, 29), only).phase)
        assertEquals(SchedulePhase.LESSON, ScheduleStateResolver.resolve(day.atTime(8, 30), only).phase)
        assertEquals(SchedulePhase.DONE, ScheduleStateResolver.resolve(day.atTime(9, 10), only).phase)
    }

    @Test fun nextSchoolDateSkipsSundayAndEmptyDays() {
        val sunday = LocalDate.of(2026, 12, 27)
        val next = ScheduleStateResolver.nextSchoolDate(
            sunday.minusDays(1),
            hasLessons = { it == sunday.plusDays(1) },
            isHoliday = { false }
        )
        assertEquals(sunday.plusDays(1), next)
    }

    @Test fun nextSchoolDateSkipsHoliday() {
        val start = LocalDate.of(2026, 12, 24)
        val holiday = start.plusDays(1)
        val next = ScheduleStateResolver.nextSchoolDate(
            start,
            hasLessons = { it == holiday || it == start.plusDays(2) },
            isHoliday = { it == holiday }
        )
        assertEquals(start.plusDays(2), next)
    }

    @Test fun supportsNineLessonsWithoutTruncatingTheDay() {
        val nine = (1..9).map { TimedLesson(it, "Предмет $it", 480 + (it-1)*50, 520 + (it-1)*50) }
        assertEquals(9, nine.size)
        val last = ScheduleStateResolver.resolve(day.atTime(15, 0), nine)
        assertEquals(SchedulePhase.LESSON, last.phase)
        assertEquals(9, last.mainLesson?.number)
    }
}
EOF

# Glass style backgrounds; all use clipped rounded shapes and layered highlights.
cat > app/src/main/res/drawable/bg_style_dark.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
 <item><shape android:shape="rectangle"><gradient android:angle="135" android:startColor="#E61E2740" android:endColor="#E6141A28"/><corners android:radius="22dp"/><stroke android:width="1dp" android:color="#33FFFFFF"/></shape></item>
 <item android:top="1dp" android:left="1dp" android:right="1dp"><shape android:shape="rectangle"><gradient android:angle="90" android:startColor="#2EFFFFFF" android:centerColor="#08FFFFFF" android:endColor="#00FFFFFF"/><corners android:radius="21dp"/></shape></item>
</layer-list>
EOF
cat > app/src/main/res/drawable/bg_style_blue.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
 <item><shape android:shape="rectangle"><gradient android:angle="135" android:startColor="#E62A3550" android:endColor="#E63D5575"/><corners android:radius="22dp"/><stroke android:width="1dp" android:color="#55FFFFFF"/></shape></item>
 <item android:top="1dp" android:left="1dp" android:right="1dp"><shape android:shape="rectangle"><gradient android:angle="90" android:startColor="#38FFFFFF" android:centerColor="#0AFFFFFF" android:endColor="#00FFFFFF"/><corners android:radius="21dp"/></shape></item>
</layer-list>
EOF
cat > app/src/main/res/drawable/bg_style_warm.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
 <item><shape android:shape="rectangle"><gradient android:angle="135" android:startColor="#E6C9923F" android:endColor="#E68F5228"/><corners android:radius="22dp"/><stroke android:width="1dp" android:color="#55FFFFFF"/></shape></item>
 <item android:top="1dp" android:left="1dp" android:right="1dp"><shape android:shape="rectangle"><gradient android:angle="90" android:startColor="#38FFFFFF" android:centerColor="#0AFFFFFF" android:endColor="#00FFFFFF"/><corners android:radius="21dp"/></shape></item>
</layer-list>
EOF


cat > app/src/main/java/com/poco/schedulewidget/WidgetSettings.kt <<'EOF'
package com.poco.schedulewidget

import android.content.Context

object WidgetSettings {
    private const val PREFS = "schedule_widget_prefs"
    private const val KEY_STYLE = "widget_style"
    private const val KEY_OPACITY = "glass_opacity"
    private const val KEY_HIGHLIGHT = "glass_highlight"
    private const val KEY_ACCENT = "widget_accent"
    const val AUTO_SUBJECT = -1
    const val DARK = 0
    const val BLUE_GLASS = 1
    const val WARM = 2

    fun style(context: Context): Int =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getInt(KEY_STYLE, DARK).coerceIn(0, 2)
    fun opacity(context: Context): Int =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getInt(KEY_OPACITY, 85).coerceIn(0, 100)
    fun highlight(context: Context): Int =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getInt(KEY_HIGHLIGHT, 70).coerceIn(0, 100)

    fun setStyle(context: Context, value: Int) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putInt(KEY_STYLE, value.coerceIn(0, 2)).apply()
    }
    fun setOpacity(context: Context, value: Int) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putInt(KEY_OPACITY, value.coerceIn(0, 100)).apply()
    }
    fun setHighlight(context: Context, value: Int) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putInt(KEY_HIGHLIGHT, value.coerceIn(0, 100)).apply()
    }
    fun accent(context: Context): Int =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getInt(KEY_ACCENT, -2)
    fun setAccent(context: Context, color: Int) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putInt(KEY_ACCENT, color).apply()
    }
    fun resolvedAccent(context: Context, subjectColor: Int): Int =
        when (val value=accent(context)) { AUTO_SUBJECT -> subjectColor; -2 -> 0xFF4FC3F7.toInt(); else -> value }

    fun background(context: Context, style: Int): Int {
        val styleName = when (style) { BLUE_GLASS -> "blue"; WARM -> "warm"; else -> "dark" }
        val opacityStep = ((opacity(context) + 12) / 25 * 25).coerceIn(0, 100)
        val highlightStep = ((highlight(context) + 12) / 25 * 25).coerceIn(0, 100)
        val name = "bg_style_${styleName}_${opacityStep}_${highlightStep}"
        return context.resources.getIdentifier(name, "drawable", context.packageName)
            .takeIf { it != 0 } ?: when (style) {
                BLUE_GLASS -> R.drawable.bg_style_blue
                WARM -> R.drawable.bg_style_warm
                else -> R.drawable.bg_style_dark
            }
    }

    fun label(style: Int): String = when (style) {
        BLUE_GLASS -> "Синее стекло"
        WARM -> "Тёплый"
        else -> "Тёмный"
    }
}
EOF


cat > app/src/main/res/layout/widget_schedule_tall.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android" android:id="@+id/root"
 android:layout_width="match_parent" android:layout_height="match_parent" android:orientation="vertical"
 android:background="@drawable/bg_style_dark" android:padding="12dp">
 <LinearLayout android:layout_width="match_parent" android:layout_height="wrap_content" android:orientation="horizontal" android:gravity="center_vertical">
  <ImageView android:id="@+id/status_icon" android:layout_width="16dp" android:layout_height="16dp" android:src="@drawable/ic_status_book"/>
  <TextView android:id="@+id/status" android:layout_width="0dp" android:layout_height="wrap_content" android:layout_weight="1" android:layout_marginStart="6dp" android:text="СЕЙЧАС УРОК" android:textColor="#4FC3F7" android:textSize="12sp" android:textStyle="bold" android:maxLines="1"/>
  <TextView android:id="@+id/day" android:layout_width="wrap_content" android:layout_height="wrap_content" android:text="ЧТ" android:textColor="#B9C8DC" android:textSize="11sp"/>
 </LinearLayout>
 <LinearLayout android:layout_width="match_parent" android:layout_height="wrap_content" android:orientation="horizontal" android:gravity="center_vertical" android:paddingTop="8dp" android:paddingBottom="8dp">
  <FrameLayout android:layout_width="48dp" android:layout_height="48dp">
   <ImageView android:id="@+id/subject_halo" android:layout_width="48dp" android:layout_height="48dp" android:src="@drawable/subject_halo"/>
   <ImageView android:id="@+id/subject_icon" android:layout_width="44dp" android:layout_height="44dp" android:layout_gravity="center" android:src="@drawable/ic_atom"/>
  </FrameLayout>
  <LinearLayout android:layout_width="0dp" android:layout_height="wrap_content" android:layout_weight="1" android:orientation="vertical" android:layout_marginStart="8dp">
   <TextView android:id="@+id/current" android:layout_width="match_parent" android:layout_height="wrap_content" android:text="Физика" android:textColor="#FFFFFF" android:textSize="20sp" android:textStyle="bold" android:maxLines="1" android:ellipsize="end"/>
   <TextView android:id="@+id/next_time" android:layout_width="match_parent" android:layout_height="wrap_content" android:text="08:30 – 09:15" android:textColor="#C5E7F5" android:textSize="12sp" android:maxLines="1"/>
   <TextView android:id="@+id/next_name" android:layout_width="match_parent" android:layout_height="wrap_content" android:text="До конца · 12 мин" android:textColor="#FFFFFF" android:textSize="11sp" android:maxLines="1"/>
   <Chronometer android:id="@+id/timer" android:layout_width="match_parent" android:layout_height="wrap_content" android:textColor="#4ADE9A" android:textSize="14sp" android:textStyle="bold" android:format="%s"/>
  </LinearLayout>
  <ImageView android:id="@+id/ring" android:layout_width="36dp" android:layout_height="36dp" android:src="@drawable/ring_placeholder"/>
 </LinearLayout>
 <LinearLayout android:layout_width="match_parent" android:layout_height="wrap_content" android:orientation="horizontal" android:gravity="center_vertical">
  <TextView android:layout_width="0dp" android:layout_height="wrap_content" android:layout_weight="1" android:text="РАСПИСАНИЕ ДНЯ" android:textColor="#9CCDE0" android:textSize="10sp" android:textStyle="bold"/>
  <TextView android:id="@+id/btn_next_day" android:layout_width="24dp" android:layout_height="24dp" android:gravity="center" android:background="@drawable/btn_circle" android:text="↻" android:textColor="#FFFFFF"/>
 </LinearLayout>
 <LinearLayout android:id="@+id/lessons_container" android:layout_width="match_parent" android:layout_height="0dp" android:layout_weight="1" android:orientation="vertical" android:paddingTop="4dp"/>
</LinearLayout>
EOF

cat > app/src/main/res/layout/widget_schedule_large.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android" android:id="@+id/root"
 android:layout_width="match_parent" android:layout_height="match_parent" android:orientation="vertical"
 android:background="@drawable/bg_style_dark" android:padding="16dp">
 <LinearLayout android:layout_width="match_parent" android:layout_height="wrap_content" android:orientation="horizontal" android:gravity="center_vertical">
  <ImageView android:id="@+id/status_icon" android:layout_width="18dp" android:layout_height="18dp" android:src="@drawable/ic_status_book"/>
  <TextView android:id="@+id/status" android:layout_width="0dp" android:layout_height="wrap_content" android:layout_weight="1" android:layout_marginStart="6dp" android:text="СЕЙЧАС УРОК" android:textColor="#4FC3F7" android:textSize="12sp" android:textStyle="bold"/>
  <TextView android:id="@+id/day" android:layout_width="wrap_content" android:layout_height="wrap_content" android:text="ЧТ" android:textColor="#B9C8DC" android:textSize="12sp"/>
  <TextView android:id="@+id/btn_next_day" android:layout_width="28dp" android:layout_height="28dp" android:layout_marginStart="8dp" android:gravity="center" android:background="@drawable/btn_circle" android:text="↻" android:textColor="#FFFFFF"/>
 </LinearLayout>
 <LinearLayout android:layout_width="match_parent" android:layout_height="wrap_content" android:orientation="horizontal" android:gravity="center_vertical" android:paddingTop="8dp" android:paddingBottom="10dp">
  <FrameLayout android:layout_width="52dp" android:layout_height="52dp">
   <ImageView android:id="@+id/subject_halo" android:layout_width="52dp" android:layout_height="52dp" android:src="@drawable/subject_halo"/>
   <ImageView android:id="@+id/subject_icon" android:layout_width="48dp" android:layout_height="48dp" android:layout_gravity="center" android:src="@drawable/ic_atom"/>
  </FrameLayout>
  <LinearLayout android:layout_width="0dp" android:layout_height="wrap_content" android:layout_weight="1" android:orientation="vertical" android:layout_marginStart="10dp">
   <TextView android:id="@+id/current" android:layout_width="match_parent" android:layout_height="wrap_content" android:text="Физика" android:textColor="#FFFFFF" android:textSize="32sp" android:textStyle="bold" android:maxLines="1" android:ellipsize="end"/>
   <TextView android:id="@+id/next_name" android:layout_width="match_parent" android:layout_height="wrap_content" android:text="До конца урока" android:textColor="#C9D7E8" android:textSize="12sp" android:maxLines="1"/>
   <Chronometer android:id="@+id/timer" android:layout_width="match_parent" android:layout_height="wrap_content" android:textColor="#4ADE9A" android:textSize="20sp" android:textStyle="bold" android:format="%s"/>
  </LinearLayout>
  <LinearLayout android:layout_width="wrap_content" android:layout_height="wrap_content" android:orientation="vertical" android:gravity="end">
   <TextView android:id="@+id/next_time" android:layout_width="wrap_content" android:layout_height="wrap_content" android:text="00:18" android:textColor="#4ADE9A" android:textSize="20sp" android:textStyle="bold"/>
   <ImageView android:id="@+id/ring" android:layout_width="34dp" android:layout_height="34dp" android:src="@drawable/ring_placeholder"/>
  </LinearLayout>
 </LinearLayout>
 <LinearLayout android:layout_width="match_parent" android:layout_height="wrap_content" android:orientation="horizontal" android:gravity="center_vertical" android:paddingBottom="4dp">
  <TextView android:layout_width="0dp" android:layout_height="wrap_content" android:layout_weight="1" android:text="НОМЕР · ПРЕДМЕТ" android:textColor="#91A8C6" android:textSize="10sp" android:textStyle="bold"/>
  <TextView android:layout_width="100dp" android:layout_height="wrap_content" android:text="ВРЕМЯ" android:textColor="#91A8C6" android:textSize="10sp" android:textStyle="bold"/>
  <TextView android:layout_width="52dp" android:layout_height="wrap_content" android:text="КАБ." android:textColor="#91A8C6" android:textSize="10sp" android:textStyle="bold"/>
 </LinearLayout>
 <LinearLayout android:id="@+id/lessons_container" android:layout_width="match_parent" android:layout_height="0dp" android:layout_weight="1" android:orientation="vertical"/>
</LinearLayout>
EOF


cat > app/src/main/res/drawable/glass_panel.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
 <item><shape android:shape="rectangle"><solid android:color="#16FFFFFF"/><corners android:radius="10dp"/><stroke android:width="1dp" android:color="#28FFFFFF"/></shape></item>
 <item android:bottom="5dp" android:left="1dp" android:right="1dp"><shape android:shape="rectangle"><gradient android:angle="90" android:startColor="#20FFFFFF" android:endColor="#00FFFFFF"/><corners android:radius="9dp"/></shape></item>
</layer-list>
EOF


# Generate static combinations for adjustable glass material (5x5 per palette).
for style in dark blue warm; do
  case "$style" in
    dark) start="1E2740"; finish="141A28" ;;
    blue) start="2A3550"; finish="3D5575" ;;
    warm) start="C9923F"; finish="8F5228" ;;
  esac
  for opacity in 0 25 50 75 100; do
    for highlight in 0 25 50 75 100; do
      printf -v bg_alpha '%02X' "$((opacity*255/100))"
      printf -v hi_alpha '%02X' "$((highlight*75/100))"
      cat > "app/src/main/res/drawable/bg_style_${style}_${opacity}_${highlight}.xml" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
 <item><shape android:shape="rectangle"><gradient android:angle="135" android:startColor="#${bg_alpha}${start}" android:endColor="#${bg_alpha}${finish}"/><corners android:radius="22dp"/><stroke android:width="1dp" android:color="#44FFFFFF"/></shape></item>
 <item android:top="1dp" android:left="1dp" android:right="1dp"><shape android:shape="rectangle"><gradient android:angle="90" android:startColor="#${hi_alpha}FFFFFF" android:centerColor="#08FFFFFF" android:endColor="#00FFFFFF"/><corners android:radius="21dp"/></shape></item>
</layer-list>
EOF
    done
  done
done


cat > app/src/main/res/drawable/glass_panel_active.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
 <item><shape android:shape="rectangle"><solid android:color="#386478D8"/><corners android:radius="10dp"/><stroke android:width="1dp" android:color="#66A9C6FF"/></shape></item>
 <item android:bottom="5dp" android:left="1dp" android:right="1dp"><shape android:shape="rectangle"><gradient android:angle="90" android:startColor="#30FFFFFF" android:endColor="#00FFFFFF"/><corners android:radius="9dp"/></shape></item>
</layer-list>
EOF

# ---------------------------------------------------------------------------
# 11. README
# ---------------------------------------------------------------------------
cat > README.md <<'EOF'
# ScheduleWidget — адаптивное расписание для Android

Kotlin + Android AppWidgetProvider + RemoteViews. Package name: `com.poco.schedulewidget`.
Min SDK 26. Существующее расписание хранится локально в SharedPreferences.

## Размеры
- S: компактный 2×2.
- M: широкий 4×2.
- T: узкий высокий 2×3 / 2×4.
- L: широкий высокий 4×3 / 4×4 и больше.

Android 12+ выбирает макет через `RemoteViews(Map<SizeF, RemoteViews>)`; Android 8–11 — по опциям виджета.

## Состояния и расписание
Движок различает урок, перемену, ожидание первого урока, окончание дня, выходной и пустое расписание. Суббота считается учебным днём, воскресенье — выходным. Время берётся из часового пояса устройства.
Уроки вводятся по одному на строку. Необязательный кабинет: `Физика | 203`.
Звонки можно задавать отдельно для каждого дня; если дневное значение ещё не сохранено, используется прежний общий график.

## Кастомные предметные и статусные иконки
Иконки — собственные VectorDrawable в `app/src/main/res/drawable`, а не системные emoji. Словарь предметов находится в `app/src/main/java/com/poco/schedulewidget/SubjectConfig.kt`: у каждого `SubjectStyle` заданы название, варианты написания, drawable и цвет ореола. Добавь новый `SubjectStyle` в список `subjects`, укажи существующий `R.drawable.*` или создай новый drawable с таким именем. Уже настроены атом для физики, график для алгебры, геометрическая фигура, колба, глобус, мяч, щит, перо/книга и дополнительные предметы.

Главная иконка выводится крупно с цветным стеклянным ореолом; в строках расписания используется уменьшенная версия той же картинки. Иконки статуса также векторные: до 10:30 — чашка, позднее утром — солнце, ночью — луна, на перемене — молния, после занятий — наушники, в пятницу после 17:00 — пальма/салют.

**Как заменить картинку вручную:** положи PNG/WebP в `app/src/main/res/drawable/` (имя файла — только строчные латинские буквы, цифры и `_`, например `ic_subject_physics.png`) и замени ссылку на ресурс в `SubjectConfig.kt` на `R.drawable.ic_subject_physics`. Для векторной SVG Android напрямую не использует: экспортируй её в Android VectorDrawable XML либо PNG. Для собственной картинки можно сохранить текущее имя ресурса — тогда менять Kotlin-код не потребуется. Не помещай картинки в `mipmap`.

## Оформление
Три стеклянные темы: «Тёмный», «Синее стекло», «Тёплый». Настраиваются прозрачность фона, яркость блика и цвет акцента (готовая палитра, собственный HEX или цвет предмета).
Размытие системных обоев не используется: RemoteViews не предоставляет такой возможности. Блики и кромки реализованы статическими слоями Drawable.

## Сборка
Открой GitHub Actions в репозитории и скачай артефакт `ScheduleWidget-APK`. Для установки распакуй ZIP и открой APK на телефоне. `ScheduleWidget-Source` содержит сгенерированный Android-проект.
`fix.sh` оставлен только как предупреждение об устаревшем скрипте; используй `bash setup.sh`.

## Проверка
GitHub Actions запускает unit-тесты и собирает debug APK. Фактическое отображение и поведение конкретного POCO/HyperOS launcher необходимо дополнительно проверить на устройстве.
EOF
