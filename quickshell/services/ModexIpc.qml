import QtQuick
import Quickshell
import Quickshell.Io
import "../config"

Item {
    id: root

    Timer {
        id: customTimer
        interval: 3500
        onTriggered: {
            if (Config.notchState === "custom" && !Config.notchPinned) {
                Config.notchState = "idle";
            }
        }
    }

    IpcHandler {
        target: "modex"

        function setTheme(name: string): string {
            Config.setTheme(name);
            return "theme=" + Config.theme;
        }

        function cycleTheme(): string {
            Config.cycleTheme();
            return "theme=" + Config.theme;
        }

        function setLayout(name: string): string {
            Config.setBarStyle(name);
            return "barStyle=" + Config.barStyle;
        }

        function cycleLayout(): string {
            Config.cycleBarStyle();
            return "barStyle=" + Config.barStyle;
        }

        function setBarStyle(name: string): string {
            Config.setBarStyle(name);
            return "barStyle=" + Config.barStyle;
        }

        function toggleCalendar(): string {
            Config.toggleControlCenter("");
            return "controlCenter=" + Config.controlCenterOpen;
        }

        function toggleSpotlight(): string {
            Config.toggleSpotlight();
            return "spotlight=" + Config.spotlightOpen;
        }

        function toggleFocus(): string {
            Config.toggleFocusTimer();
            return "focus=" + (Config.focusRunning ? Config.focusTimeStr : "paused");
        }

        function toggleMedia(): string {
            if (Config.notchState === "media") Config.dismissNotch();
            else Config.openNotch("media", true);
            return "state=" + Config.notchState;
        }

        function openAssistant(initialPrompt: string): string {
            if (initialPrompt && initialPrompt.length > 0) {
                Config.assistantPrompt = initialPrompt;
            }
            else if (Config.notchState === "gemini") {
                Config.dismissNotch();
                return "assistant=closed";
            }
            Config.assistantMode = "ready";
            Config.openNotch("gemini", true);
            return "assistant=open";
        }

        function setAssistantState(mode: string, text: string): string {
            Config.assistantMode = mode || "ready";
            if (text !== undefined) Config.assistantResponse = text;
            if (mode === "idle") {
                Config.dismissNotch();
            } else {
                Config.openNotch("gemini", true);
            }
            return "assistant=" + Config.assistantMode;
        }

        function showCustom(title: string, subtitle: string, icon: string, durationMs: int): string {
            Config.customTitle = title || "";
            Config.customSubtitle = subtitle || "";
            Config.customIcon = (icon && icon.length > 0) ? icon : "✦";
            Config.openNotch("custom", false);
            customTimer.interval = (durationMs && durationMs > 0) ? durationMs : 3500;
            customTimer.restart();
            return "custom=shown";
        }

        function dismiss(): string {
            Config.dismissNotch();
            Config.closeControlCenter();
            Config.spotlightOpen = false;
            return "state=idle";
        }
    }
}
