package com.iamdeny.dailyfood

import android.app.Application
import com.yandex.mapkit.MapKitFactory

class MainApplication : Application() {
    override fun onCreate() {
        MapKitFactory.setApiKey("d63a2266-fef7-47f7-a4e7-44d3727aed91")
        super.onCreate()
    }
}
