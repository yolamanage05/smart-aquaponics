# Smart Integrated Aquaponics
`npm install && npm start` -> http://localhost:3000 (admin / admin123, simulator aktif).

Perangkat asli: `SIMULATE=0 MQTT_URL=mqtt://localhost:1883 DATABASE_URL=postgres://user:pass@localhost/aqua DEVICE_KEY=... ADMIN_PASSWORD=... npm start`

ESP32 publish JSON ke `aqua/<id>/data`, subscribe `aqua/<id>/cmd` (`{"key":"pump","value":"ON"}`).
id: irrigation (soil, pump), feeder (feedPct, feeder), aquaculture (turbidity, filter), waterlevel (level, pump).
Dispenser mengirim `feeder:"OFF"` setelah selesai memberi pakan. Aktifkan password di Mosquitto.

Mobile: lihat mobile/README.md.

## Jalankan lengkap (HTTPS, Mosquitto, PostgreSQL)
Salin `.env.example` ke `.env`, isi, lalu `docker compose up -d --build`. Login: `admin` + ADMIN_PASSWORD.
MQTT user `aqua`. `DOMAIN` publik mendapat sertifikat HTTPS otomatis; `localhost` memakai sertifikat lokal. Port 1883 tidak terenkripsi, pakai di jaringan tepercaya.

## Tanpa Docker
`npm install && npm --prefix web install && npm --prefix web run build && npm start`

## FCM
Buat project Firebase dengan aplikasi Android `id.ac.polmanbabel.smart_campus`. Taruh `google-services.json` di `mobile/`, service account di `secrets/fcm.json`.
