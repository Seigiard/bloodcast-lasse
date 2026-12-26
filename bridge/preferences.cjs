const { createElement: h } = require("react");
const { preferenceData } = require("./state.cjs");
const { sensitive } = require("./forms.cjs");

function configure(context, api) {
  const { Form, ActionPanel, Action, useNavigation } = api;
  const { fields, save } = preferenceData(context);
  const controls = {
    textfield: Form.TextField, textarea: Form.TextArea, checkbox: Form.Checkbox,
    dropdown: Form.Dropdown, file: Form.TextField, directory: Form.TextField,
  };
  const editable = fields.filter(({ type, name, title }) =>
    Object.hasOwn(controls, type ?? "textfield") && !sensitive(name) && !sensitive(title));
  return function Preferences() {
    const { pop } = useNavigation();
    async function submit(values) {
      save(values);
      await api.showHUD("Preferences saved");
      pop();
    }
    if (!fields.length) return h(api.Detail, { markdown: "No preferences for this command." });
    const action = editable.length && h(ActionPanel, null,
      h(Action.SubmitForm, { title: "Save Preferences", onSubmit: submit }));
    const rows = editable.map((field) => {
      const { id, title, name, type, scope, placeholder, description, label, value, required } = field;
      const control = controls[type ?? "textfield"];
      const options = field.data?.map(({ title, value }) => h(Form.Dropdown.Item, { key: value, title, value }));
      const caption = title || label || name;
      return h(control, {
        key: id, id, title: scope === "command" ? `${caption} · Command` : caption,
        placeholder, label, info: description, defaultValue: value, required,
      }, options);
    });
    if (editable.length !== fields.length) {
      rows.push(h(Form.Description, { key: "unsupported", text: "Passwords, secrets and unsupported preference types cannot be edited here." }));
    }
    return h(Form, { navigationTitle: "Preferences", actions: action }, rows);
  };
}

module.exports = { configure };
