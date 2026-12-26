const PRINT_WIDTH = 80;

export function formatLikePrettier(json: string, indentUnit: string) {
  let out = "";
  let depth = 0;
  let column = 0;
  const width = (text: string) => text.replace(/\t/g, "  ").length;
  const write = (text: string) => {
    out += text;
    column += width(text);
  };
  const newline = () => {
    if (depth > 128 || out.length > 4_000_000) throw new RangeError();
    out += "\n" + indentUnit.repeat(depth);
    column = width(indentUnit) * depth;
  };

  for (let i = 0; i < json.length; i++) {
    const char = json[i];
    const array = char === "[" ? plainArray(json, i) : undefined;

    if (array && array.items.length > 0) {
      const inline = "[" + array.items.join(", ") + "]";
      if (column + inline.length + (array.trailingComma ? 1 : 0) <= PRINT_WIDTH) {
        write(inline);
        i = array.end;
        continue;
      }
      if (array.items.length > 1 && array.items.every((item) => /^-?\d/.test(item))) {
        write("[");
        depth++;
        newline();
        array.items.forEach((item, index) => {
          const piece = index < array.items.length - 1 ? item + "," : item;
          if (index === 0) write(piece);
          else if (column + 1 + piece.length <= PRINT_WIDTH) write(" " + piece);
          else {
            newline();
            write(piece);
          }
        });
        depth--;
        newline();
        write("]");
        i = array.end;
        continue;
      }
    }

    if (char === '"') {
      const end = stringEnd(json, i);
      write(json.slice(i, end + 1));
      i = end;
    } else if (char === "{" || char === "[") {
      let next = i + 1;
      while (/\s/.test(json[next])) next++;
      if (json[next] === (char === "{" ? "}" : "]")) {
        write(char + json[next]);
        i = next;
      } else {
        write(char);
        depth++;
        newline();
      }
    } else if (char === "}" || char === "]") {
      depth--;
      newline();
      write(char);
    } else if (char === ",") {
      write(",");
      newline();
    } else if (char === ":") {
      write(": ");
    } else if (!/\s/.test(char)) {
      write(char);
    }
  }

  return out;
}

function stringEnd(json: string, start: number) {
  let end = start + 1;
  while (end < json.length && json[end] !== '"') end += json[end] === "\\" ? 2 : 1;
  return end;
}

function plainArray(json: string, start: number) {
  const items: string[] = [];
  let item = "";
  let i = start + 1;
  for (; i < json.length && json[i] !== "]"; i++) {
    const char = json[i];
    if (char === "{" || char === "[") return undefined;
    if (char === '"') {
      const end = stringEnd(json, i);
      item += json.slice(i, end + 1);
      i = end;
    } else if (char === ",") {
      items.push(item);
      item = "";
    } else if (!/\s/.test(char)) {
      item += char;
    }
  }
  if (item) items.push(item);
  let next = i + 1;
  while (/\s/.test(json[next])) next++;
  return { items, end: i, trailingComma: json[next] === "," };
}
