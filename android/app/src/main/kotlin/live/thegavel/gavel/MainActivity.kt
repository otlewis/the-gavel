package live.thegavel.gavel

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Invitations and "your debate is starting" pop up over whatever is on
        // screen, with sound, rather than slipping quietly into the tray. The
        // manifest names this channel as the one notifications arrive on.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel("gavel_alerts", "Debate alerts", NotificationManager.IMPORTANCE_HIGH)
            channel.description = "Invitations, reminders and debates starting"
            channel.enableVibration(true)
            getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
    }
}
