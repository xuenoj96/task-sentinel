.pragma library

// Listing every installed font is slow, so look once and share the answer.
let found;
function family(fallback) {
    if (found === undefined) found = Qt.fontFamilies().includes("JetBrains Mono");
    return found ? "JetBrains Mono" : fallback;
}
