
// ---- Pushmeldingen (toegevoegd door tools/publish_web.sh; zie accounts/src/push.js) ----
// Het bericht is JSON: {title, body, url, tag}. Een tik op de melding opent het spel (of
// haalt het open venster naar voren).
self.addEventListener("push", (event) => {
	let m = {};
	try {
		m = event.data ? event.data.json() : {};
	} catch (e) {
		m = { body: event.data ? event.data.text() : "" };
	}
	event.waitUntil(self.registration.showNotification(m.title || "Parkstad Racer", {
		body: m.body || "",
		icon: "index.192x192.png",
		badge: "index.192x192.png",
		tag: m.tag || "parkstad",
		data: { url: m.url || "./" },
	}));
});
self.addEventListener("notificationclick", (event) => {
	event.notification.close();
	const url = new URL((event.notification.data && event.notification.data.url) || "./", self.registration.scope).href;
	event.waitUntil(self.clients.matchAll({ type: "window", includeUncontrolled: true }).then((list) => {
		for (const c of list) {
			if (c.url.startsWith(self.registration.scope) && "focus" in c) {
				return c.focus();
			}
		}
		return self.clients.openWindow(url);
	}));
});
