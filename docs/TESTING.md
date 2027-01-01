# Device testing guide

[← Back to README](../README.md)

These checks cover features that need a real Android phone.

## Limit reminders

1. In **Manage apps**, give one app, such as YouTube, a **3 minute** limit.
2. Open **Settings → Limit reminders**, turn the switch on and allow notifications. Allow **Display over other apps**, and optionally exclude Mindly from battery optimization.
3. Check that the permanent "Mindly is watching your app limits" notification appears.
4. Open YouTube. With the default warnings, the first arrives almost immediately and the second after about 1 minute.
5. At 3 minutes, the limit notification arrives and the reminder screen opens over YouTube.
6. Tap **Leave YouTube**, then open it again. The reminder returns within a few seconds.
7. Tap **Emergency access**. YouTube opens for 5 minutes and the dashboard shows "Unlocked until …". The reminder returns afterwards.
8. Turn off **Display over other apps** and repeat step 6. You should get notifications instead of the screen.
9. Restart the phone. The monitoring notification should return by itself.

## Unlocking with a task

1. Set up limit reminders as above, and make sure **Fitness** is selected in the Tasks tab.
2. Use the app until the reminder appears. Under **Complete a task to unlock**, choose **Walk 500 steps** and allow **Physical activity**.
3. Walk. The count can lag by a few seconds. At 500 steps, tap **Unlock**: the app opens and the dashboard shows "Unlocked until …".
4. Start a timer task, such as **Complete a breathing exercise**, and open the over-limit app while it runs. The reminder returns, and if more than a minute of use is counted, the task does not unlock the app.
