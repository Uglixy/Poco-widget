package com.poco.w
import android.app.*; import android.appwidget.*; import android.content.*; import android.graphics.*; import android.os.*; import android.text.InputType; import android.widget.*; import java.util.Calendar

class Widget : AppWidgetProvider() {
    companion object {
        val D = listOf("ПН","ВТ","СР","ЧТ","ПТ","СБ"); val DS = listOf("Пн","Вт","Ср","Чт","Пт","Сб")
        fun def(d: Int) = listOf("Разговоры о важном\nалгебра\nрусский\nлит-ра\nистория","геометрия\nфизика\nанглийский\nинформатика\nфизкультура","алгебра\nбиология\nхимия\nобществознание\nгеография","русский\nлитература\nистория\nанглийский\nОБЗР","геометрия\nфизика\nинформатика\nфизкультура\nпроект","")[d]
        fun updAll(c: Context) { val m = AppWidgetManager.getInstance(c); m.getAppWidgetIds(ComponentName(c, Widget::class.java)).forEach { upd(c, m, it) }; tick(c) }
        fun upd(c: Context, m: AppWidgetManager, id: Int) {
            val p = c.getSharedPreferences("s", 0); val v = RemoteViews(c.packageName, R.layout.widget); val cal = Calendar.getInstance()
            val td = listOf(-1,-1,0,1,2,3,4,5)[cal.get(Calendar.DAY_OF_WEEK)]
            val now = cal.get(Calendar.HOUR_OF_DAY)*60 + cal.get(Calendar.MINUTE)
            val bells = (p.getString("b", "08:30-09:15\n09:25-10:10\n10:25-11:10\n11:25-12:10\n12:20-13:05\n13:15-14:00")?:"").lines().mapNotNull { val x=it.split("-"); if(x.size==2){val a=x[0].split(":");val b=x[1].split(":"); if(a.size==2&&b.size==2)(a[0].trim().toInt()*60+a[1].trim().toInt()) to (b[0].trim().toInt()*60+b[1].trim().toInt()) else null}else null }
            fun gl(d: Int) = (p.getString("d$d", def(d))?:"").lines().map{it.trim()}.filter{it.isNotEmpty()}
            var top="УРОКИ ЗАКОНЧИЛИСЬ"; var ico="❚❚"; var main="Уроков нет"; var pr=1f; var dn=true; var nt=""; var ns=""
            if (td in 0..5 && bells.isNotEmpty()) {
                val l = gl(td); val cnt = minOf(l.size, bells.size); var f = false
                for (i in 0 until cnt) {
                    val (s, e) = bells[i]
                    if (now in s until e) { top="ИДЁТ ${i+1}-Й УРОК"; ico="▶"; main=l[i]; pr=(now-s).toFloat()/(e-s); dn=false; nt=if(i+1<cnt)"Далее в ${fmt(bells[i+1].first)}:" else "Конец в ${fmt(e)}:"; ns=if(i+1<cnt)l[i+1] else "Уроки закончатся"; f=true; break }
                    if (i>0 && now in bells[i-1].second until s) { val pe=bells[i-1].second; top="ПЕРЕМЕНА"; ico="❚❚"; main="Перерыв"; pr=(now-pe).toFloat()/(s-pe); dn=false; nt="В ${fmt(s)}:"; ns=l[i]; f=true; break }
                }
                if (!f && cnt>0 && now<bells[0].first) { top="СКОРО НАЧАЛО"; main="Уроков нет"; pr=0f; dn=false; nt="${DS[td]} в ${fmt(bells[0].first)}:"; ns=l[0] }
            }
            if (dn && bells.isNotEmpty()) { val st=if(td==-1)0 else (td+1)%6; for(o in 0..5){val d=(st+o)%6; val l=gl(d); if(l.isNotEmpty()){nt="${DS[d]} в ${fmt(bells[0].first)}:"; ns=l[0]; break}} }
            v.setTextViewText(R.id.top, top); v.setTextViewText(R.id.ico, ico); v.setTextViewText(R.id.main, main); v.setTextViewText(R.id.ntime, nt); v.setTextViewText(R.id.nsubj, ns); v.setImageViewBitmap(R.id.ring, ring(pr, dn))
            val sel = p.getInt("sel$id", if(td in 0..5)td else 0); v.setTextViewText(R.id.day, D[sel]); val sl = gl(sel)
            v.setTextViewText(R.id.list, if(sl.isEmpty())"Выходной" else sl.mapIndexed{i,s->"${i+1}. $s"}.joinToString("\n"))
            v.setOnClickPendingIntent(R.id.btn, PendingIntent.getBroadcast(c, id, Intent(c, Widget::class.java).apply{action="com.poco.w.NEXT";putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id)}, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
            v.setOnClickPendingIntent(R.id.root, PendingIntent.getActivity(c, 0, Intent(c, MainActivity::class.java), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
            m.updateAppWidget(id, v)
        }
        fun fmt(m: Int) = "${(m/60).toString().padStart(2,'0')}:${(m%60).toString().padStart(2,'0')}"
        fun ring(p: Float, dn: Boolean): Bitmap {
            val b = Bitmap.createBitmap(120, 120, Bitmap.Config.ARGB_8888); val c = Canvas(b)
            val bg = Paint(1).apply{color=Color.parseColor("#1E293B");style=Paint.Style.STROKE;strokeWidth=12f}
            val fg = Paint(1).apply{color=Color.parseColor("#3B82F6");style=Paint.Style.STROKE;strokeWidth=12f;strokeCap=Paint.Cap.ROUND}
            val r = RectF(10f,10f,110f,110f); c.drawOval(r, bg); c.drawArc(r, -90f, 360f*p, false, fg)
            if (dn) { val ch = Paint(1).apply{color=Color.WHITE;style=Paint.Style.STROKE;strokeWidth=9f;strokeCap=Paint.Cap.ROUND}; c.drawPath(Path().apply{moveTo(40f,62f);lineTo(54f,75f);lineTo(82f,46f)}, ch) }
            return b
        }
        fun tick(c: Context) {
            val am = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val pi = PendingIntent.getBroadcast(c, 999, Intent(c, Widget::class.java).apply{action="com.poco.w.TICK"}, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            val cal = Calendar.getInstance().apply{set(Calendar.SECOND,1);add(Calendar.MINUTE,1)}
            try { if(Build.VERSION.SDK_INT>=31 && !am.canScheduleExactAlarms()) am.setAndAllowWhileIdle(0, cal.timeInMillis, pi) else am.setExactAndAllowWhileIdle(0, cal.timeInMillis, pi) } catch(_: Exception){ am.setAndAllowWhileIdle(0, cal.timeInMillis, pi) }
        }
    }
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray) { ids.forEach{upd(c,m,it)}; tick(c) }
    override fun onReceive(c: Context, i: Intent) { super.onReceive(c,i); if(i.action=="com.poco.w.NEXT"){val id=i.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID,-1);if(id!=-1){val p=c.getSharedPreferences("s",0);p.edit().putInt("sel$id",(p.getInt("sel$id",0)+1)%6).apply();upd(c,AppWidgetManager.getInstance(c),id)}} else if(i.action=="com.poco.w.TICK") updAll(c) }
}

class MainActivity : Activity() {
    override fun onCreate(b: Bundle?) {
        super.onCreate(b); val p = getSharedPreferences("s", 0)
        val sc = ScrollView(this).apply{setBackgroundColor(Color.parseColor("#0F172A"))}
        val rt = LinearLayout(this).apply{orientation=LinearLayout.VERTICAL;setPadding(44,56,44,56)}
        rt.addView(TextView(this).apply{text="Настройка расписания";textSize=22f;setTextColor(Color.WHITE)})
        val ins = (0..5).map { i ->
            rt.addView(TextView(this).apply{text=Widget.D[i];textSize=14f;setTextColor(Color.parseColor("#60A5FA"));setPadding(0,16,0,6)})
            EditText(this).apply{setText(p.getString("d$i", Widget.def(i)));setTextColor(Color.WHITE);setBackgroundColor(Color.parseColor("#1E293B"));setPadding(24,20,24,20);inputType=InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_MULTI_LINE;minLines=3}.also{rt.addView(it)}
        }
        rt.addView(TextView(this).apply{text="Звонки";textSize=14f;setTextColor(Color.parseColor("#60A5FA"));setPadding(0,24,0,6)})
        val be = EditText(this).apply{setText(p.getString("b", "08:30-09:15\n09:25-10:10\n10:25-11:10\n11:25-12:10\n12:20-13:05\n13:15-14:00"));setTextColor(Color.WHITE);setBackgroundColor(Color.parseColor("#1E293B"));setPadding(24,20,24,20);inputType=InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_FLAG_MULTI_LINE;minLines=4}.also{rt.addView(it)}
        rt.addView(Button(this).apply{text="Сохранить";setBackgroundColor(Color.parseColor("#3B82F6"));setTextColor(Color.WHITE);setOnClickListener{val e=p.edit();(0..5).forEach{e.putString("d$it",ins[it].text.toString())};e.putString("b",be.text.toString()).apply();Widget.updAll(this@MainActivity);Toast.makeText(this@MainActivity,"Готово!",Toast.LENGTH_SHORT).show()}}, LinearLayout.LayoutParams(-1,-2).apply{topMargin=36})
        sc.addView(rt); setContentView(sc)
    }
}
