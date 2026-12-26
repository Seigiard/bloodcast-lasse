const { createElement: h } = require("react");
const { iconPath } = require("./catalog.cjs");
const { mount, flush } = require("./renderer.cjs");
const { Form, SubmitForm, formRows, accessoryAction } = require("./forms.cjs");

function List(props) {
  return h("list", props, props.children, props.actions, props.searchBarAccessory);
}
function Detail(props) {
  return h("detail", props, props.metadata, props.actions);
}
Detail.Metadata = Object.assign(({ children }) => h("metadata", null, children), {
  Label: "label", Link: "link", Separator: "separator",
  TagList: Object.assign(({ children }) => h("tags", null, children), { Item: "tag" }),
});
List.Section = "section";
List.EmptyView = "empty";
List.Item = Object.assign((props) => h("item", props, props.actions), { Detail });
List.Dropdown = Object.assign((props) => h("dropdown", props), { Item: "option", Section: "group" });

function Grid(props) {
  return h("grid", props, props.children, props.actions, props.searchBarAccessory);
}
Object.assign(Grid, {
  Item: List.Item, Section: List.Section, EmptyView: List.EmptyView, Dropdown: List.Dropdown,
  ItemSize: { Small: "small", Medium: "medium", Large: "large" },
  Fit: { Contain: "contain", Fill: "fill" },
  Inset: { Zero: "zero", Small: "sm", Medium: "md", Large: "lg" },
  AspectRatio: {
    One: "1", ThreeToTwo: "3/2", TwoToThree: "2/3", FourToThree: "4/3",
    ThreeToFour: "3/4", SixteenToNine: "16/9", NineToSixteen: "9/16",
  },
});

const ActionPanel = Object.assign(({ children }) => h("panel", null, children), {
  Section: "group", Submenu: "group", Item: "action",
});

function nodes(root, type) {
  if (root.type === type) return [root];
  if (root.type === "item" || root.type === "detail") return [];
  return root.children.flatMap((child) => nodes(child, type));
}

function text(value) {
  return String(value?.value ?? value ?? "");
}

function detailText(node) {
  const metadata = node.children.find((child) => child.type === "metadata");
  const fields = metadata?.children.map(({ props, children }) => {
    const value = props.text ?? props.target ?? children.map((child) => text(child.props.text)).join(", ");
    return [props.title, text(value)].filter(Boolean).join(": ");
  }) ?? [];
  return [node.props.markdown, ...fields].filter(Boolean).join("\n\n");
}

function actionsFor(node) {
  return node.children.flatMap((child) => nodes(child, "action")).map(({ props }) => props);
}

function rows(screen, assets, navigation) {
  const root = screen.children[0];
  if (!root) return { items: [], rows: [] };
  const { props } = root;
  const items = [];
  const rows = [];
  const globalActions = actionsFor(root);
  function add(id, title, subtitle, icon, actions) {
    items.push({ id, title, subtitle, icon, actions: actions.map((action) => text(action.title)) });
    rows.push(actions);
  }
  if (root.type === "form") {
    const detail = formRows(root, globalActions, add, navigation);
    return { items, rows, detail, placeholder: text(props.navigationTitle) || "Select a field to edit" };
  }
  if (root.type === "detail") {
    if (globalActions.length) add("detail", props.navigationTitle || "Actions", "", "", globalActions);
    return { items, rows, detail: detailText(root) };
  }
  const grid = root.type === "grid";
  const accessory = nodes(root, "dropdown")[0];
  if (accessory) globalActions.push(accessoryAction(accessory, navigation));
  const filter = props.filtering ?? props.enableFiltering ?? !props.onSearchTextChange;
  const terms = screen.text.trim().toLowerCase().split(/\s+/);
  for (const [index, node] of nodes(root, "item").entries()) {
    const item = node.props;
    const content = item.content?.value ?? item.content;
    const color = content?.color;
    const title = text(item.title ?? item.content?.tooltip ?? color?.dark ?? color?.light ?? color ?? item.id);
    const accessories = item.accessories?.map((entry) => text(entry.text ?? entry.tag)).filter(Boolean);
    const subtitle = text(item.subtitle ?? item.accessory?.text) || accessories?.join(" · ") || "";
    const search = [title, subtitle, ...(item.keywords ?? [])].join(" ").toLowerCase();
    if (filter && !terms.every((term) => search.includes(term))) continue;
    const actions = actionsFor(node).concat(globalActions);
    if (item.detail) actions.push({ title: "Show Details", onAction: () => navigation.push(item.detail) });
    add(String(item.id ?? index), title, subtitle, iconPath(assets, grid ? content : item.icon), actions);
  }
  const empty = nodes(root, "empty")[0]?.props;
  const detail = !items.length && empty ? [empty.title, empty.description].filter(Boolean).join("\n") : "";
  if (!items.length && !props.isLoading && globalActions.length) add("empty", empty?.title || "Actions", "", "", globalActions);
  const snapshot = { items, rows, detail, placeholder: text(props.searchBarPlaceholder) };
  if (props.isLoading) {
    snapshot.loading = true;
    snapshot.detail = "";
  }
  if (grid) {
    const columns = props.columns ?? ({ small: 8, medium: 5, large: 3 })[props.itemSize] ?? 5;
    snapshot.grid = true;
    snapshot.columns = Math.max(1, Math.min(12, Math.floor(columns) || 5));
  }
  return snapshot;
}

function createViews(api, send, fail) {
  const stack = [];
  const current = () => stack.at(-1);
  let message = "";
  let scheduled;
  let done = false;

  function publish(error) {
    clearImmediate(scheduled);
    scheduled = undefined;
    if (done) return send({ done, message });
    const screen = current();
    const { rows: actions, ...snapshot } = rows(screen, api.environment.assetsPath, { push, pop, notify });
    screen.actions = actions;
    send({ ...snapshot, depth: stack.length - 1, input: screen.text, message, error, done });
    message = "";
  }
  function update() {
    scheduled ??= setImmediate(publish);
  }
  function close() {
    done = true;
    update();
  }
  function notify(value) { message = value; update(); }
  function push(element, input = "") {
    const screen = { text: typeof input === "string" ? input : "", children: [], update };
    stack.push(screen);
    screen.unmount = mount(screen, element, () => fail("Could not render this extension view."));
  }
  function pop() {
    if (stack.length <= 1) return close();
    stack.pop().unmount();
    update();
  }
  const navigation = { push, pop };
  function Action(props) { return h("action", props); }
  Action.SubmitForm = SubmitForm;
  Action.Style = { Regular: "regular", Destructive: "destructive" };
  Action.Push = ({ title, target, onPush }) => h(Action, {
    title, onAction: () => { push(target); onPush?.(); },
  });
  function nativeAction(title, run) {
    return (props) => h(Action, {
      title: props.title ?? title,
      async onAction() {
        await run(props);
        await props.onAction?.();
        close();
      },
    });
  }
  Action.CopyToClipboard = nativeAction("Copy to Clipboard", async ({ content, onCopy, concealed, transient }) => {
    await api.Clipboard.copy(content, { concealed, transient });
    await onCopy?.(content);
    message = "Copied to Clipboard";
  });
  Action.Paste = nativeAction("Paste", async ({ content, onPaste }) => {
    await api.Clipboard.paste(content);
    await onPaste?.(content);
  });
  async function open({ url, target, path, application, onOpen }) {
    const destination = url ?? target ?? path;
    await api.open(destination, application);
    await onOpen?.(destination);
  }
  Action.OpenInBrowser = nativeAction("Open in Browser", open);
  Action.Open = nativeAction("Open", open);
  Action.OpenWith = nativeAction("Open With", open);
  Action.ShowInFinder = nativeAction("Show in Finder", ({ path }) => api.showInFinder(path));
  Object.assign(api, {
    Action, ActionPanel, List, Grid, Detail, Form, SubmitFormAction: SubmitForm,
    useNavigation: () => navigation,
    closeMainWindow: async () => close(),
    popToRoot: async () => { while (stack.length > 1) pop(); },
  });

  async function dispatch(request) {
    const screen = current();
    if (request.op === "back") {
      pop();
    } else if (request.op === "search") {
      screen.text = text(request.text);
      const props = screen.children[0]?.props;
      await flush(() => props?.onSearchTextChange?.(screen.text));
    } else if (request.op === "action") {
      const action = screen.actions?.[request.index]?.[request.action ?? 0];
      if (!action?.onAction) return publish("Action not available.");
      await flush(() => action.onAction());
    }
    update();
  }
  return {
    notify, push,
    start(Command, props) {
      push(h(Command, props));
      process.on("message", (request) => dispatch(request).catch(() => publish("Extension action failed.")));
    },
  };
}

module.exports = createViews;
