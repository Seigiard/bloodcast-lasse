const { createElement: h, useState, useImperativeHandle } = require("react");

const unsupportedSecret = "Secure input is not supported. No password was collected.";

function sensitive(name) {
  return /pass(word|phrase|wd)|secret|(api|private)[-_ ]?key|(access|refresh|auth)[-_ ]?token|^token$/i.test(name);
}

function field(kind) {
  return function Field({ ref, value, defaultValue, onChange, ...props }) {
    const [draft, setDraft] = useState(defaultValue);
    function commit(next) {
      setDraft(next);
      onChange?.(next);
    }
    useImperativeHandle(ref, () => ({ focus() {}, reset: () => commit(defaultValue) }));
    return h("field", { ...props, kind, value: value === undefined ? draft : value, commit });
  };
}

function Form(props) {
  return h("form", props, props.children, props.actions);
}
Object.assign(Form, {
  TextField: field("text"), TextArea: field("area"), PasswordField: field("password"),
  Checkbox: field("check"), FilePicker: field("files"),
  DatePicker: Object.assign(field("date"), { Type: { Date: "date", DateTime: "date_time" } }),
  Dropdown: Object.assign(field("choice"), { Item: "option", Section: "group" }),
  TagPicker: Object.assign(field("tags"), { Item: "option", Section: "group" }),
  Description: "description", Separator: () => null,
  DropdownItem: "option", DropdownSection: "group", TagPickerItem: "option",
});

function SubmitForm({ title = "Submit Form", onSubmit }) {
  return h("action", { title, onSubmit });
}

function options(node) {
  return node.children.flatMap((child) => child.type === "option" ? [child.props] : options(child));
}

function initialValue({ kind, value }, choices) {
  if (value !== undefined && value !== null) return value;
  switch (kind) {
    case "check": return false;
    case "date": return null;
    case "files":
    case "tags": return [];
    case "choice": return choices[0]?.value ?? "";
    default: return "";
  }
}

function format(value, props) {
  if (value instanceof Date) return value.toISOString().slice(0, props.type === "date" ? 10 : undefined);
  if (Array.isArray(value)) return value.join("\n");
  return String(value ?? "");
}

function editRow(title, subtitle, onAction, actionTitle = "Apply") {
  return h("item", { key: title, title, subtitle }, h("action", { title: actionTitle, onAction }));
}

function Editor({ props, title, value, accept, notify }) {
  const [draft, setDraft] = useState(format(value, props));
  const apply = () => {
    let next = draft;
    if (props.kind === "files") next = draft.split("\n").filter(Boolean);
    if (props.kind === "date") {
      next = draft ? new Date(draft) : null;
      if (next && (!Number.isFinite(next.getTime()) || next < props.min || next > props.max)) {
        return notify("Enter a valid date within the allowed range.");
      }
    }
    accept(next);
  };
  return h("list", {
    filtering: false, searchBarPlaceholder: props.placeholder || title, onSearchTextChange: setDraft,
  }, editRow(`Apply ${title}`, draft || "Empty", apply));
}

function Picker({ props, title, choices, value, accept }) {
  const multiple = props.kind === "tags";
  const [selected, setSelected] = useState(multiple ? value : [value]);
  return h("list", { searchBarPlaceholder: title, onSearchTextChange: props.onSearchTextChange },
    multiple && editRow("Apply Selection", `${selected.length} selected`, () => accept(selected)),
    choices.map((choice) => {
      const checked = selected.includes(choice.value);
      return editRow(choice.title, checked ? "Selected" : "", () => {
        if (!multiple) return accept(choice.value);
        setSelected(checked ? selected.filter((v) => v !== choice.value) : [...selected, choice.value]);
      }, multiple ? "Toggle" : "Select");
    }));
}

function accessoryAction(node, { push, pop }) {
  const { props } = node;
  const title = props.tooltip || props.placeholder || "Filter";
  const choices = options(node);
  const value = props.value ?? props.defaultValue ?? choices[0]?.value;
  const accept = (next) => {
    pop();
    props.onChange?.(next);
  };
  return { title, onAction: () => push(h(Picker, { props, title, choices, value, accept })) };
}

function formRows(root, actions, add, { push, pop, notify }) {
  const fields = root.children.filter((child) => child.type === "field");
  const values = Object.create(null);
  let problem = "";
  for (const node of fields) {
    const props = node.props;
    const { id, kind, label, onBlur, onFocus, commit } = props;
    const title = props.title || label || id;
    if (kind === "password" || sensitive(id) || sensitive(title)) {
      problem = unsupportedSecret;
      add(id, title, unsupportedSecret, "", [{ title: "Unavailable", onAction: () => notify(unsupportedSecret) }]);
      continue;
    }
    const choices = options(node);
    const value = initialValue(props, choices);
    values[id] = value;
    if (props.error) problem ||= `${title}: ${props.error}`;
    if (props.required && (value == null || value === "" || value.length === 0)) problem ||= `${title} is required.`;
    const event = (type, value) => ({ type, target: { id, value } });
    const edit = () => {
      onFocus?.(event("focus", value));
      const accept = (next) => {
        if (kind !== "check") pop();
        commit(next);
        onBlur?.(event("blur", next));
      };
      if (kind === "check") return accept(!value);
      const picker = kind === "choice" || kind === "tags";
      push(h(picker ? Picker : Editor, { props, title, value, choices, accept, notify }),
        picker ? "" : format(value, props));
    };
    let subtitle = format(value, props);
    if (kind === "check") subtitle = [label !== title && label, value ? "On" : "Off"].filter(Boolean).join(" · ");
    if (kind === "choice" || kind === "tags") {
      const selected = kind === "choice" ? [value] : value;
      subtitle = selected.map((v) => choices.find((item) => item.value === v)?.title ?? v).join(", ");
    }
    add(id, title, props.error || subtitle || props.placeholder || props.info || "Not set", "", [
      { title: kind === "check" ? "Toggle" : "Edit", onAction: edit },
    ]);
  }
  actions.forEach((action, index) => {
    const onAction = action.onSubmit ? async () => {
      if (problem) return notify(problem);
      if (await action.onSubmit({ ...values }) === false) notify("Check the highlighted fields.");
    } : action.onAction;
    add(`form-action-${index}`, action.title, "", "", [{ title: action.title, onAction }]);
  });
  return root.children.filter((child) => child.type === "description")
    .map(({ props }) => [props.title, props.text].filter(Boolean).join(": ")).join("\n\n");
}

module.exports = { Form, SubmitForm, formRows, sensitive, accessoryAction };
