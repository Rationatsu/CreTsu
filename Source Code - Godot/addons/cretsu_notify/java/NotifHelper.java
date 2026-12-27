package art.rationatsu.cretsu.notify;

import android.app.AlarmManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.os.Build;

public class NotifHelper {
    private static final int REQ = 4711;

    private static int flags(boolean noCreate) {
        int f = noCreate ? PendingIntent.FLAG_NO_CREATE : PendingIntent.FLAG_UPDATE_CURRENT;
        if (Build.VERSION.SDK_INT >= 23) f |= PendingIntent.FLAG_IMMUTABLE;
        return f;
    }

    public static void schedule(Object ctxObj, int seconds, String title, String body) {
        Context ctx = ((Context) ctxObj).getApplicationContext();
        AlarmManager am = (AlarmManager) ctx.getSystemService(Context.ALARM_SERVICE);
        Intent i = new Intent(ctx, NotifReceiver.class);
        i.putExtra("title", title);
        i.putExtra("body", body);
        PendingIntent pi = PendingIntent.getBroadcast(ctx, REQ, i, flags(false));
        long at = System.currentTimeMillis() + seconds * 1000L;
        if (Build.VERSION.SDK_INT >= 23) {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi);
        } else {
            am.set(AlarmManager.RTC_WAKEUP, at, pi);
        }
    }

    public static void cancel(Object ctxObj) {
        Context ctx = ((Context) ctxObj).getApplicationContext();
        AlarmManager am = (AlarmManager) ctx.getSystemService(Context.ALARM_SERVICE);
        PendingIntent pi = PendingIntent.getBroadcast(ctx, REQ, new Intent(ctx, NotifReceiver.class), flags(true));
        if (pi != null) {
            am.cancel(pi);
            pi.cancel();
        }
    }
}
