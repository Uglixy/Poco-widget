#!/usr/bin/env bash
# ============================================================================
#  ScheduleWidget 3.0 — расписание уроков для HyperOS (POCO X8 Pro)
#  4x2 / 2x2 · цвета/прозрачность/углы · 2 недели · сокращённые звонки
#  каникулы · кабинеты · ДЗ-заметки · экспорт/импорт JSON
#  Kotlin 2.0.21 · AGP 8.7.2 · Gradle 8.10.2 · minSdk 26 · target/compileSdk 35
#
#  bash setup.sh        — создать ./ScheduleWidget
#  bash setup.sh --git  — то же + git init + первый коммит
#  SKIP_WRAPPER=1       — не генерировать gradle wrapper (используется в CI)
# ============================================================================
set -euo pipefail

ROOT="ScheduleWidget"
mkdir -p "$ROOT/.github/workflows"
mkdir -p "$ROOT/app/src/main/java/com/poco/schedulewidget"
mkdir -p "$ROOT/app/src/main/res/layout"
mkdir -p "$ROOT/app/src/main/res/drawable"
mkdir -p "$ROOT/app/src/main/res/xml"
mkdir -p "$ROOT/app/src/main/res/values"
mkdir -p "$ROOT/app/src/main/res/mipmap-anydpi-v26"
cd "$ROOT"

# ---------------------------------------------------------------------------
# 1. CI — САМОЛЕЧЕНИЕ: если есть setup.sh, пересоздаём проект и собираем его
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
        uses: actions/checkout@v4

      - name: Set up Java 17 (Temurin)
        uses: actions/setup-java@v4
        with:
          distribution: temurin
          java-version: '17'

      - name: Set up Gradle 8.10.2
        uses: gradle/actions/setup-gradle@v4
        with:
          gradle-version: '8.10.2'

      - name: Prepare project (self-healing)
        run: |
          if [ -f setup.sh ]; then
            SKIP_WRAPPER=1 bash setup.sh
            echo "PROJECT_DIR=ScheduleWidget" >> "$GITHUB_ENV"
          elif [ -f settings.gradle.kts ]; then
            echo "PROJECT_DIR=." >> "$GITHUB_ENV"
          elif [ -f ScheduleWidget/settings.gradle.kts ]; then
            echo "PROJECT_DIR=ScheduleWidget" >> "$GITHUB_ENV"
          else
            echo "::error::Не найден ни setup.sh, ни settings.gradle.kts"
            exit 1
          fi

      - name: Build debug APK
        working-directory: ${{ env.PROJECT_DIR }}
        run: gradle assembleDebug --no-daemon --stacktrace

      - name: Upload APK artifact
        uses: actions/upload-artifact@v4
        with:
          name: ScheduleWidget-APK
          path: ${{ env.PROJECT_DIR }}/app/build/outputs/apk/debug/app-debug.apk
          if-no-files-found: error
          retention-days: 30
EOF

# ---------------------------------------------------------------------------
# 2. Gradle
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
        versionCode = 3
        versionName = "3.0"
    }

    buildTypes {
        debug { isMinifyEnabled = false }
        release {
            isMinifyEnabled = false
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
}
EOF

cat > app/proguard-rules.pro <<'EOF'
# Minify выключен.
EOF

cat > .gitignore <<'EOF'
.gradle/
build/
app/build/
local.properties
.idea/
*.iml
captures/
.DS_Store
EOF

# ---------------------------------------------------------------------------
# 3. Manifest + widget info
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

        <activity
            android:name=".HomeworkDialogActivity"
            android:exported="false"
            android:theme="@style/HomeworkDialog"
            android:excludeFromRecents="true"
            android:noHistory="true"
            android:taskAffinity=""
            android:launchMode="singleInstance"
            android:windowSoftInputMode="adjustResize|stateVisible"/>

        <receiver
            android:name=".ScheduleWidgetProvider"
            android:exported="true"
            android:label="@string/widget_label">
            <intent-filter>
                <action android:name="android.appwidget.action.APPWIDGET_UPDATE"/>
                <action android:name="com.poco.schedulewidget.TICK"/>
                <action android:name="com.poco.schedulewidget.CYCLE_DAY"/>
                <action android:name="com.poco.schedulewidget.RESET_DAY"/>
                <action android:name="com.poco.schedulewidget.TOGGLE_COMPACT"/>
                <action android:name="com.poco.schedulewidget.AUTO_TODAY"/>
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
    android:minWidth="110dp"
    android:minHeight="110dp"
    android:minResizeWidth="110dp"
    android:minResizeHeight="110dp"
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
# 4. ПОЛНЫЙ виджет 4x2 (строки генерируются циклом)
# ---------------------------------------------------------------------------
{
cat <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<FrameLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:id="@+id/root"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:background="@drawable/widget_bg">

    <ImageView
        android:id="@+id/bg_image"
        android:layout_width="match_parent"
        android:layout_height="match_parent"
        android:scaleType="fitXY"
        android:importantForAccessibility="no"/>

    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="match_parent"
        android:orientation="horizontal"
        android:baselineAligned="false"
        android:padding="12dp">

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
                android:textColor="#3B82F6"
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

                <ImageView
                    android:id="@+id/icon"
                    android:layout_width="14dp"
                    android:layout_height="14dp"
                    android:scaleType="fitCenter"
                    android:importantForAccessibility="no"/>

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
                        android:id="@+id/next_big"
                        android:layout_width="match_parent"
                        android:layout_height="wrap_content"
                        android:text="Следующий: Физика в 10:25"
                        android:textColor="#FFFFFF"
                        android:textSize="14sp"
                        android:textStyle="bold"
                        android:maxLines="2"
                        android:ellipsize="end"
                        android:lineSpacingExtra="1dp"
                        android:includeFontPadding="false"/>

                    <TextView
                        android:id="@+id/next_small"
                        android:layout_width="match_parent"
                        android:layout_height="wrap_content"
                        android:layout_marginTop="2dp"
                        android:text="До звонка · 12 мин"
                        android:textColor="#9AA4BB"
                        android:textSize="11sp"
                        android:maxLines="1"
                        android:ellipsize="end"
                        android:includeFontPadding="false"/>
                </LinearLayout>
            </LinearLayout>
        </RelativeLayout>

        <RelativeLayout
            android:layout_width="124dp"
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
                android:letterSpacing="0.1"
                android:includeFontPadding="false"/>

            <TextView
                android:id="@+id/btn_toggle"
                android:layout_width="22dp"
                android:layout_height="22dp"
                android:layout_alignParentTop="true"
                android:layout_toStartOf="@id/day"
                android:layout_marginEnd="8dp"
                android:background="@drawable/btn_circle"
                android:gravity="center"
                android:text="«"
                android:textColor="#C9D2E3"
                android:textSize="12sp"
                android:textStyle="bold"
                android:contentDescription="@string/toggle_desc"/>

            <TextView
                android:id="@+id/btn_next_day"
                android:layout_width="30dp"
                android:layout_height="30dp"
                android:layout_alignParentBottom="true"
                android:layout_alignParentEnd="true"
                android:background="@drawable/btn_circle"
                android:gravity="center"
                android:text="↻"
                android:textColor="#C9D2E3"
                android:textSize="15sp"
                android:textStyle="bold"
                android:contentDescription="@string/btn_day_desc"/>

            <LinearLayout
                android:id="@+id/rows_box"
                android:layout_width="match_parent"
                android:layout_height="match_parent"
                android:layout_below="@id/btn_toggle"
                android:layout_above="@id/btn_next_day"
                android:layout_marginTop="5dp"
                android:layout_marginBottom="4dp"
                android:orientation="vertical">
EOF

row_texts=("1. Алгебра" "2. Русский язык" "3. Литература" "4. Английский язык" "" "" "" "")
for i in 0 1 2 3 4 5 6 7; do
  if [ "$i" -lt 4 ]; then vis="visible"; else vis="gone"; fi
  text="${row_texts[$i]}"
  cat <<EOF
                <LinearLayout
                    android:id="@+id/row_$i"
                    android:layout_width="match_parent"
                    android:layout_height="wrap_content"
                    android:layout_marginTop="2dp"
                    android:orientation="horizontal"
                    android:gravity="center_vertical"
                    android:visibility="$vis">
                    <TextView
                        android:id="@+id/lesson_$i"
                        android:layout_width="0dp"
                        android:layout_height="wrap_content"
                        android:layout_weight="1"
                        android:text="$text"
                        android:textColor="#C9D2E3"
                        android:textSize="10.5sp"
                        android:maxLines="1"
                        android:ellipsize="end"
                        android:includeFontPadding="false"/>
                    <FrameLayout
                        android:id="@+id/badge_wrap_$i"
                        android:layout_width="wrap_content"
                        android:layout_height="wrap_content"
                        android:layout_marginStart="4dp"
                        android:visibility="gone">
                        <ImageView
                            android:id="@+id/badge_bg_$i"
                            android:layout_width="match_parent"
                            android:layout_height="match_parent"
                            android:scaleType="fitXY"
                            android:importantForAccessibility="no"/>
                        <TextView
                            android:id="@+id/badge_$i"
                            android:layout_width="wrap_content"
                            android:layout_height="wrap_content"
                            android:paddingStart="5dp"
                            android:paddingEnd="5dp"
                            android:paddingTop="1dp"
                            android:paddingBottom="1dp"
                            android:textSize="9sp"
                            android:textStyle="bold"
                            android:maxLines="1"
                            android:includeFontPadding="false"/>
                    </FrameLayout>
                </LinearLayout>
EOF
done

cat <<'EOF'
            </LinearLayout>
        </RelativeLayout>
    </LinearLayout>
</FrameLayout>
EOF
} > app/src/main/res/layout/widget_schedule.xml

# ---------------------------------------------------------------------------
# 5. КОМПАКТНЫЙ 2x2 — ПОЛНОСТЬЮ закрытый файл
# ---------------------------------------------------------------------------
cat > app/src/main/res/layout/widget_schedule_compact.xml <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<FrameLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:id="@+id/root"
    android:layout_width="match_parent"
    android:layout_height="match_parent">

    <FrameLayout
        android:id="@+id/card"
        android:layout_width="match_parent"
        android:layout_height="match_parent"
        android:layout_gravity="center"
        android:background="@drawable/widget_bg">

        <ImageView
            android:id="@+id/bg_image"
            android:layout_width="match_parent"
            android:layout_height="match_parent"
            android:scaleType="fitXY"
            android:importantForAccessibility="no"/>

        <LinearLayout
            android:layout_width="match_parent"
            android:layout_height="match_parent"
            android:orientation="vertical"
            android:padding="10dp">

            <LinearLayout
                android:layout_width="match_parent"
                android:layout_height="wrap_content"
                <TextView
                    android:layout_width="match_parent"
                    android:layout_height="wrap_content"
                    android:text="Расписание"
                    android:textColor="#FFFFFF"
                    android:textSize="16sp"
                    android:textStyle="bold"/>
        </LinearLayout>
    </FrameLayout>
</FrameLayout>
EOF
