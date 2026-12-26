import Toybox.Complications;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;

class CityStatus {
    var reply as Boolean = false;
    var preview as String? = null;
    var night as Boolean = false;
    var remainingSeconds as Number = 0;
    var durationSeconds as Number = 0;
    private var refreshAt as Number = 0;
    private var sunrise as Number = 21600;
    private var sunset as Number = 64800;
    private var inboxId as Complications.Id?;
    private var endId as Complications.Id?;
    private var durationId as Complications.Id?;
    private var previewId as Complications.Id?;

    private function discover() as Void {
        var items = Complications.getComplications();
        for (var item = items.next(); item != null; item = items.next()) {
            var label = item.longLabel;
            if ("Companion Inbox".equals(label)) { inboxId = item.complicationId; }
            if ("Companion Deadline".equals(label)) { endId = item.complicationId; }
            if ("Companion Duration".equals(label)) { durationId = item.complicationId; }
            if ("Companion Preview".equals(label)) { previewId = item.complicationId; }
        }
    }

    function companion() as Complications.Id? {
        return inboxId;
    }

    private function value(id as Complications.Id?) as Object? {
        if (id != null) {
            try {
                return Complications.getComplication(id).value;
            } catch (e instanceof Complications.ComplicationNotFoundException) {
                if (id == inboxId) { inboxId = null; }
                if (id == endId) { endId = null; }
                if (id == durationId) { durationId = null; }
                if (id == previewId) { previewId = null; }
            }
        }
        return null;
    }

    private function read(id as Complications.Id?, fallback as Number) as Number {
        var v = value(id);
        return v instanceof Number ? v : fallback;
    }

    function update() as Void {
        var now = Time.now().value();
        var clock = System.getClockTime();
        var local = clock.hour * 3600 + clock.min * 60 + clock.sec;
        if (now >= refreshAt || now < refreshAt - 300) {
            refreshAt = now + 300;
            if (inboxId == null || endId == null || durationId == null || previewId == null) { discover(); }
            sunrise = read(new Complications.Id(Complications.COMPLICATION_TYPE_SUNRISE), 21600);
            sunset = read(new Complications.Id(Complications.COMPLICATION_TYPE_SUNSET), 64800);
        }
        reply = read(inboxId, 0) == 1;
        var text = reply ? value(previewId) : null;
        preview = text instanceof String && text.length() > 0 ? text : null;
        var deadline = read(endId, 0);
        durationSeconds = read(durationId, 0);
        night = local < sunrise || local >= sunset;
        remainingSeconds = deadline > now && durationSeconds > 0 ? deadline - now : 0;
        if (remainingSeconds > durationSeconds) { remainingSeconds = durationSeconds; }
    }

    function timerActive() as Boolean {
        return durationSeconds > 0 && remainingSeconds > 0;
    }
}
