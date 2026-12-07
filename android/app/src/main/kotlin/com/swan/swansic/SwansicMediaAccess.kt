package com.swan.swansic

import android.service.notification.NotificationListenerService

// Android requires notification-listener access to enumerate other apps' media sessions.
// No notification content is read, stored or transmitted by SWANSIC.
class SwansicMediaAccess : NotificationListenerService()
