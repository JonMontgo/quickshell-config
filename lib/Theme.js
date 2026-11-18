.pragma library

// ---------------------------------------------------------------------------
// Nord palette
// ---------------------------------------------------------------------------

// Polar Night
const nord0 = "#2e3440";
const nord1 = "#3b4252";
const nord2 = "#434c5e";
const nord3 = "#4c566a";

// Snow Storm
const nord4 = "#d8dee9";
const nord5 = "#e5e9f0";
const nord6 = "#eceff4";

// Frost
const nord7 = "#8fbcbb";
const nord8 = "#88c0d0";
const nord9 = "#81a1c1";
const nord10 = "#5e81ac";

// Aurora
const nord11 = "#bf616a";
const nord12 = "#d08770";
const nord13 = "#ebcb8b";
const nord14 = "#a3be8c";
const nord15 = "#b48ead";

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

// Add an alpha channel to a #rrggbb colour. `alpha` is two hex digits (00-ff).
function withAlpha(hex, alpha) {
    if (!hex || hex.length !== 7 || hex.charAt(0) !== "#")
        return hex;
    return "#" + alpha + hex.substring(1);
}

// ---------------------------------------------------------------------------
// Semantic aliases
// ---------------------------------------------------------------------------

const bg = nord0;
const bgAlpha = withAlpha(nord0, "99");
const base = nord1;
const base2 = nord2;
const hover = nord3;
const border = nord3;
const borderSoft = withAlpha(nord3, "80");
const surface = withAlpha(nord0, "f2");
const overlay = withAlpha(nord0, "e6");
const scrim = "#99000000";

const text = nord5;
const textBright = nord6;
const textDim = nord4;
const muted = "#8f9aad";
const dim = "#616e88";

const accent = nord8;
const accent2 = nord7;
const accentBlue = nord10;
const accentAlpha = withAlpha(nord8, "40");

const green = nord14;
const greenAlpha = withAlpha(nord14, "33");
const yellow = nord13;
const yellowAlpha = withAlpha(nord13, "33");
const orange = nord12;
const orangeAlpha = withAlpha(nord12, "33");
const red = nord11;
const redAlpha = withAlpha(nord11, "33");
const purple = nord15;

// ---------------------------------------------------------------------------
// Fonts and geometry
// ---------------------------------------------------------------------------

const font = "Hack Nerd Font";
const fontMono = "Hack Nerd Font Mono";
const fontSize = 13;
const fontSizeSmall = 11;
const fontSizeLarge = 16;
const fontSizeXL = 22;

const fontSizeTitle = 18;
const fontSizeInput = 16;
const fontSizeRow = 15;
const fontSizeSub = 12;
const fontSizeHint = 11;
const fontSizeIcon = 20;
const fontSizeHuge = 24;

const radius = 8;
const radiusSmall = 4;
const radiusLarge = 12;
const gap = 4;
const padding = 8;
