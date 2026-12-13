#!/usr/bin/env bash
# fix.sh — чинит compact-layout и проверяет ВСЕ файлы проекта
set -euo pipefail

if   [ -f settings.gradle.kts ]; then P="."
elif [ -f ScheduleWidget/settings.gradle.kts ]; then P="ScheduleWidget"
else echo "Не найден settings.gradle.kts — запусти из корня репо или проекта"; exit 1; fi
cd "$P"
L="app/src/main/res/layout"
mkdir -p "$L"

cat > "$L/widget_schedule_compact.xml" <<'EOF'
<?xml version="1.0" encoding="utf-8"?>
<FrameLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:id="@+id/root" android:layout_width="match_parent" android:layout_height="match_parent">
    <FrameLayout android:id="@+id/card" android:layout_width="match_parent" android:layout_height="match_parent">
        <ImageView android:id="@+id/bg_image" android:layout_width="match_parent" android:layout_height="match_parent" android:scaleType="fitXY" android:importantForAccessibility="no"/>
        <RelativeLayout android:layout_width="match_parent" android:layout_height="match_parent" android:padding="10dp">
            <TextView android:id="@+id/btn_toggle" android:layout_width="22dp" android:layout_height="22dp" android:layout_alignParentTop="true" android:layout_alignParentEnd="true" android:background="@drawable/btn_circle" android:gravity="center" android:text="»" android:textColor="#C9D2E3" android:textSize="12sp" android:textStyle="bold"/>
            <TextView android:id="@+id/status" android:layout_width="match_parent" android:layout_height="wrap_content" android:layout_alignParentTop="true" android:layout_toStartOf="@id/btn_toggle" android:layout_marginEnd="6dp" android:text="ИДЁТ УРОК" android:textColor="#3B82F6" android:textSize="9.5sp" android:textStyle="bold" android:maxLines="1" android:ellipsize="end" android:includeFontPadding="false"/>
            <LinearLayout android:id="@+id/cur_row" android:layout_width="match_parent" android:layout_height="wrap_content" android:layout_below="@id/status" android:layout_marginTop="5dp" android:orientation="horizontal" android:gravity="center_vertical">
                <ImageView android:id="@+id/icon" android:layout_width="12dp" android:layout_height="12dp" android:scaleType="fitCenter" android:importantForAccessibility="no"/>
                <TextView android:id="@+id/current" android:layout_width="match_parent" android:layout_height="wrap_content" android:layout_marginStart="6dp" android:text="Алгебра" android:textColor="#FFFFFF" android:textSize="15sp" android:textStyle="bold" android:maxLines="1" android:ellipsize="end" android:includeFontPadding="false"/>
            </LinearLayout>
            <ImageView android:id="@+id/ring" android:layout_width="38dp" android:layout_height="38dp" android:layout_alignParentBottom="true" android:scaleType="fitCenter" android:src="@drawable/ring_placeholder"/>
            <LinearLayout android:layout_width="match_parent" android:layout_height="wrap_content" android:layout_alignParentBottom="true" android:layout_toEndOf="@id/ring" android:layout_marginStart="8dp" android:orientation="vertical">
                <TextView android:id="@+id/next_big" android:layout_width="match_parent" android:layout_height="wrap_content" android:text="Следующий: Физика в 10:25" android:textColor="#FFFFFF" android:textSize="11.5sp" android:textStyle="bold" android:maxLines="2" android:ellipsize="end" android:includeFontPadding="false"/>
                <TextView android:id="@+id/next_small" android:layout_width="match_parent" android:layout_height="wrap_content" android:layout_marginTop="1dp" android:text="До звонка · 12 мин" android:textColor="#9AA4BB" android:textSize="9.5sp" android:maxLines="1" android:ellipsize="end" android:includeFontPadding="false"/>
            </LinearLayout>
        </RelativeLayout>
    </FrameLayout>
</FrameLayout>
EOF
cp "$L/widget_schedule_compact.xml" "$L/widget_compact.xml"
echo "compact-layout перезаписан: $(wc -l < "$L/widget_schedule_compact.xml") строк"

python3 - <<'PY'
import glob, os, sys, xml.dom.minidom
bad = []
need = ["settings.gradle.kts","build.gradle.kts","app/build.gradle.kts",
 "app/src/main/AndroidManifest.xml","app/src/main/res/xml/schedule_widget_info.xml",
 "app/src/main/res/layout/widget_schedule.xml","app/src/main/res/layout/widget_schedule_compact.xml",
 "app/src/main/res/layout/activity_main.xml","app/src/main/res/values/strings.xml",
 "app/src/main/res/values/colors.xml","app/src/main/res/values/themes.xml",
 "app/src/main/res/drawable/widget_bg.xml","app/src/main/res/drawable/btn_circle.xml",
 "app/src/main/res/drawable/ring_placeholder.xml","app/src/main/res/drawable/scroll_thumb.xml",
 "app/src/main/res/drawable/text_cursor.xml","app/src/main/res/drawable/dialog_bg.xml",
 "app/src/main/res/drawable/widget_preview.xml","app/src/main/res/drawable/ic_launcher_foreground.xml",
 "app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml","app/src/main/res/mipmap-anydpi-v26/ic_launcher_round.xml"]
kt = ["ScheduleRepo","WidgetTheme","ScheduleEngine","WidgetRenderer","ScheduleWidgetProvider",
      "HomeworkDialogActivity","MainActivity"]
need += [f"app/src/main/java/com/poco/schedulewidget/{n}.kt" for n in kt]

print("\n--- НАЛИЧИЕ ФАЙЛОВ ---")
for f in need:
    if os.path.isfile(f): print(f"  OK   {f}")
    else: bad.append(f); print(f"  НЕТ  {f}")

print("\n--- XML ---")
for f in sorted(glob.glob("app/src/main/res/**/*.xml", recursive=True)) + ["app/src/main/AndroidManifest.xml"]:
    if not os.path.isfile(f): continue
    n = len(open(f, encoding="utf-8").read().splitlines())
    try:
        xml.dom.minidom.parse(f); print(f"  OK   {n:4d} строк  {f}")
    except Exception as e:
        bad.append(f); print(f"  БИТ  {n:4d} строк  {f}  <- {e}")

print("\n--- KOTLIN ---")
for f in sorted(glob.glob("app/src/main/java/**/*.kt", recursive=True)):
    s = open(f, encoding="utf-8").read(); n = len(s.splitlines())
    o, c = s.count("{"), s.count("}")
    if o != c: bad.append(f); print(f"  БИТ  {n:4d} строк  {f}  скобки {{={o} }}={c}")
    elif not s.rstrip().endswith("}"): bad.append(f); print(f"  БИТ  {n:4d} строк  {f}  обрезан конец")
    else: print(f"  OK   {n:4d} строк  {f}")

print("\n--- ID В РАЗМЕТКЕ ---")
full = open("app/src/main/res/layout/widget_schedule.xml", encoding="utf-8").read() if os.path.isfile("app/src/main/res/layout/widget_schedule.xml") else ""
comp = open("app/src/main/res/layout/widget_schedule_compact.xml", encoding="utf-8").read()
ids_full = ["root","bg_image","status","icon","current","ring","next_big","next_small","day","btn_toggle","btn_next_day"]
for i in range(8): ids_full += [f"row_{i}",f"lesson_{i}",f"badge_wrap_{i}",f"badge_bg_{i}",f"badge_{i}"]
for i in ids_full:
    if f'@+id/{i}"' not in full: bad.append("widget_schedule.xml:"+i); print(f"  НЕТ ID {i} в widget_schedule.xml")
for i in ["root","card","bg_image","status","btn_toggle","icon","current","ring","next_big","next_small"]:
    if f'@+id/{i}"' not in comp: bad.append("compact:"+i); print(f"  НЕТ ID {i} в compact")
print("  ID проверены")

print("\n=== ИТОГ ===")
if bad:
    print("ПРОБЛЕМЫ:", len(bad)); [print(" -", b) for b in bad]; sys.exit(1)
print("Все файлы на месте, XML валиден, Kotlin сбалансирован. Можно собирать.")
PY
