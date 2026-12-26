import Toybox.Application;
import Toybox.Complications;
import Toybox.Lang;
import Toybox.WatchUi;

class HeliopolisApp extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        var view = new HeliopolisView();
        return [view, new HeliopolisDelegate(view.mStatus)];
    }
}

class HeliopolisDelegate extends WatchUi.WatchFaceDelegate {
    private var mStatus as CityStatus;

    function initialize(status as CityStatus) {
        WatchFaceDelegate.initialize();
        mStatus = status;
    }

    function onPress(event as WatchUi.ClickEvent) as Boolean {
        var companion = mStatus.companion();
        if (companion == null) { return false; }
        try {
            Complications.exitTo(companion);
            return true;
        } catch (e instanceof Lang.Exception) {
            return false;
        }
    }
}
