import Clutter from 'gi://Clutter';
import GLib from 'gi://GLib';
import St from 'gi://St';

import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as WindowPreviewModule from 'resource:///org/gnome/shell/ui/windowPreview.js';

const WINDOW_OVERLAY_FADE_TIME = 200;
const WINDOW_SCALE_TIME = 200;
const WINDOW_ACTIVE_SIZE_INC = 5;

function keepTitleVisible(preview) {
    if (!preview?._title)
        return;
    try {
        preview._title.remove_transition('opacity');
    } catch {
        // Ignore if the actor has no active transition.
    }
    preview._title.show();
    preview._title.opacity = 255;
}

export default class AlwaysShowWindowTitlesExtension extends Extension {
    enable() {
        const proto = WindowPreviewModule.WindowPreview.prototype;

        this._origInit = proto._init;
        this._origShowOverlay = proto.showOverlay;
        this._origHideOverlay = proto.hideOverlay;

        const origInit = this._origInit;
        proto._init = function (...args) {
            origInit.apply(this, args);
            keepTitleVisible(this);
        };

        proto.showOverlay = function (animate) {
            if (!this._overlayEnabled || this._overlayShown)
                return;

            this._overlayShown = true;
            this._restack();
            keepTitleVisible(this);

            if (this._windowCanClose()) {
                const ongoingTransition = this._closeButton.get_transition('opacity');
                if (!(animate && ongoingTransition &&
                      ongoingTransition.get_interval().peek_final_value() === 255)) {
                    this._closeButton.opacity = 0;
                    this._closeButton.show();
                    this._closeButton.ease({
                        opacity: 255,
                        duration: animate ? WINDOW_OVERLAY_FADE_TIME : 0,
                        mode: Clutter.AnimationMode.EASE_OUT_QUAD,
                    });
                }
            }

            const [width, height] = this.window_container.get_size();
            const {scaleFactor} = St.ThemeContext.get_for_stage(global.stage);
            const activeExtraSize = WINDOW_ACTIVE_SIZE_INC * 2 * scaleFactor;
            const origSize = Math.max(width, height);
            const scale = origSize > 0 ? (origSize + activeExtraSize) / origSize : 1;

            this.window_container.ease({
                scale_x: scale,
                scale_y: scale,
                duration: animate ? WINDOW_SCALE_TIME : 0,
                mode: Clutter.AnimationMode.EASE_OUT_QUAD,
            });

            this.emit('show-chrome');
        };

        proto.hideOverlay = function (animate) {
            if (!this._overlayShown)
                return;

            this._overlayShown = false;
            this._restack();
            keepTitleVisible(this);

            const ongoingTransition = this._closeButton.get_transition('opacity');
            if (!(animate && ongoingTransition &&
                  ongoingTransition.get_interval().peek_final_value() === 0)) {
                this._closeButton.opacity = 255;
                this._closeButton.ease({
                    opacity: 0,
                    duration: animate ? WINDOW_OVERLAY_FADE_TIME : 0,
                    mode: Clutter.AnimationMode.EASE_OUT_QUAD,
                    onComplete: () => this._closeButton.hide(),
                });
            }

            this.window_container.ease({
                scale_x: 1,
                scale_y: 1,
                duration: animate ? WINDOW_SCALE_TIME : 0,
                mode: Clutter.AnimationMode.EASE_OUT_QUAD,
            });
        };

        this._overviewShowingId = Main.overview.connect('showing', () => {
            this._queueEnsureTitles();
        });
        this._overviewShownId = Main.overview.connect('shown', () => {
            this._queueEnsureTitles();
        });

        this._queueEnsureTitles();
    }

    disable() {
        const proto = WindowPreviewModule.WindowPreview.prototype;
        if (this._origInit)
            proto._init = this._origInit;
        if (this._origShowOverlay)
            proto.showOverlay = this._origShowOverlay;
        if (this._origHideOverlay)
            proto.hideOverlay = this._origHideOverlay;

        if (this._overviewShowingId) {
            Main.overview.disconnect(this._overviewShowingId);
            this._overviewShowingId = 0;
        }
        if (this._overviewShownId) {
            Main.overview.disconnect(this._overviewShownId);
            this._overviewShownId = 0;
        }
        if (this._ensureTitlesId) {
            GLib.source_remove(this._ensureTitlesId);
            this._ensureTitlesId = 0;
        }
        this._origInit = null;
        this._origShowOverlay = null;
        this._origHideOverlay = null;
    }

    _queueEnsureTitles() {
        if (this._ensureTitlesId)
            return;
        this._ensureTitlesId = GLib.idle_add(GLib.PRIORITY_DEFAULT_IDLE, () => {
            this._ensureTitlesId = 0;
            this._ensureAllTitles();
            return GLib.SOURCE_REMOVE;
        });
    }

    _ensureAllTitles() {
        const visit = (actor, depth = 0) => {
            if (!actor || depth > 40)
                return;
            if (actor._title?.has_style_class_name?.('window-caption'))
                keepTitleVisible(actor);

            let children = [];
            try {
                children = actor.get_children?.() ?? [];
            } catch {
                children = [];
            }
            for (const child of children)
                visit(child, depth + 1);
        };

        visit(Main.layoutManager?.uiGroup ?? global.stage);
    }
}
