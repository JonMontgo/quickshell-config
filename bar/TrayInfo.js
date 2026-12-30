.pragma library

// Readable name and status line for a system tray item.

function title(item) {
    if (!item)
        return "";
    var t = String(item.title || item.id || "").replace(/_status_icon_\d+$/, "").replace(/_/g, " ").trim();
    return t ? t.charAt(0).toUpperCase() + t.slice(1) : "Tray item";
}

function status(item) {
    if (!item)
        return "";
    var name = title(item).toLowerCase();
    return [item.tooltipTitle, item.tooltipDescription].map(function(part) {
        return String(part || "").replace(/<[^>]*>/g, "").trim();
    }).filter(function(part) {
        return part && part.toLowerCase() !== name && part !== String(item.id || "");
    }).join(" · ");
}
