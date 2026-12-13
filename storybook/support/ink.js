// What an element is without its colour: the element drawn again in black and white, so that two of them can be
// compared by their shape alone.

const copy = (element, change) => {
  const twin = element.cloneNode(false);
  const style = getComputedStyle(element);
  for (const name of style) twin.style.setProperty(name, style.getPropertyValue(name));
  change(element, twin);
  for (const child of element.childNodes) {
    if (child.nodeType === Node.ELEMENT_NODE) twin.append(copy(child, change));
    else if (child.nodeType === Node.TEXT_NODE) twin.append(child.data);
  }
  return twin;
};

/**
 * The pixels of `element` as `true` (ink) and `false` (paper), row by row, at `width` by `height`. `change(element,
 * twin)` may alter each copied element first, as to leave out a word.
 */
export async function inkOf(element, {width, height, change = () => {}}) {
  const twin = copy(element, change);
  twin.style.margin = "0";
  twin.setAttribute("xmlns", "http://www.w3.org/1999/xhtml");
  const svg =
    `<svg xmlns="http://www.w3.org/2000/svg" width="${width}" height="${height}">` +
    `<foreignObject width="100%" height="100%">${new XMLSerializer().serializeToString(twin)}</foreignObject></svg>`;
  const image = new Image();
  image.src = `data:image/svg+xml;charset=utf-8,${encodeURIComponent(svg)}`;
  await image.decode();
  const canvas = Object.assign(document.createElement("canvas"), {width, height});
  const context = canvas.getContext("2d");
  context.fillStyle = "white";
  context.fillRect(0, 0, width, height);
  context.drawImage(image, 0, 0);
  const {data} = context.getImageData(0, 0, width, height);
  return Array.from({length: width * height}, (_, index) => (data[index * 4] + data[index * 4 + 1] + data[index * 4 + 2]) / 3 < 160);
}

/** How many pixels two drawings of the same size do not share. */
export const differingPixels = (one, other) => one.filter((ink, index) => ink !== other[index]).length;
