import QtQuick

/*
 * EventQueue.qml
 * Central arbiter for Dynamic Island temporary activity pulses and state transitions.
 * Fixes BUG-022: Implements per-module event replacement/deduplication, queue depth capping, and debouncing.
 */
QtObject {
    id: queue

    // Event priorities
    readonly property int priorityAmbient: 0
    readonly property int priorityNormal: 1
    readonly property int priorityMedium: 2
    readonly property int priorityUrgent: 3

    // Active event details
    property string activeModuleId: ""
    property string activeReason: ""
    property int currentPriority: 0
    property bool hasActiveEvent: false
    property color activeAccentColor: "#c77dff"

    // Default duration in milliseconds
    property int defaultDurationMs: 3500
    readonly property int maxPendingQueueSize: 5

    // Internal queue array of { moduleId, reason, priority, durationMs, accentColor }
    property var _pendingEvents: []

    // Timer to automatically expire active event and revert to compact state
    property Timer _expireTimer: Timer {
        interval: queue.defaultDurationMs
        repeat: false
        onTriggered: queue.popNextEvent()
    }

    function postEvent(moduleId, reason, priority, durationMs, accentColor) {
        if (durationMs === undefined || durationMs <= 0) durationMs = defaultDurationMs;
        if (priority === undefined) priority = priorityNormal;

        // Case 1: Active event is from the same module -> update reason & reset timer without re-queuing
        if (hasActiveEvent && activeModuleId === moduleId) {
            activeReason = reason;
            if (accentColor) activeAccentColor = accentColor;
            currentPriority = Math.max(currentPriority, priority);
            _expireTimer.stop();
            _expireTimer.interval = durationMs;
            _expireTimer.start();
            return;
        }

        // Case 2: Preempt currently active event if new event has strictly higher priority
        if (!hasActiveEvent || priority > currentPriority) {
            _activateEvent(moduleId, reason, priority, durationMs, accentColor);
            return;
        }

        // Case 3: Queue event, replacing any existing pending event from the same module (deduplication)
        var list = [];
        for (var i = 0; i < _pendingEvents.length; i++) {
            if (_pendingEvents[i].moduleId !== moduleId) {
                list.push(_pendingEvents[i]);
            }
        }

        // Enforce queue depth limit (evict lowest priority item if full)
        if (list.length >= maxPendingQueueSize) {
            list.pop();
        }

        list.push({
            moduleId: moduleId,
            reason: reason,
            priority: priority,
            durationMs: durationMs,
            accentColor: accentColor || "#c77dff"
        });

        // Sort descending by priority
        list.sort(function(a, b) { return b.priority - a.priority; });
        _pendingEvents = list;
    }

    function _activateEvent(moduleId, reason, priority, durationMs, accentColor) {
        activeModuleId = moduleId;
        activeReason = reason;
        currentPriority = priority;
        activeAccentColor = accentColor || "#c77dff";
        hasActiveEvent = true;

        _expireTimer.stop();
        _expireTimer.interval = durationMs;
        _expireTimer.start();
    }

    function popNextEvent() {
        if (_pendingEvents.length > 0) {
            var next = _pendingEvents.shift();
            _activateEvent(next.moduleId, next.reason, next.priority, next.durationMs, next.accentColor);
        } else {
            hasActiveEvent = false;
            activeModuleId = "";
            activeReason = "";
            currentPriority = 0;
            _expireTimer.stop();
        }
    }

    function clearModuleEvents(moduleId) {
        if (activeModuleId === moduleId) {
            popNextEvent();
        }
        var filtered = _pendingEvents.filter(function(e) { return e.moduleId !== moduleId; });
        _pendingEvents = filtered;
    }
}
