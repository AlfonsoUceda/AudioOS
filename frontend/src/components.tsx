import { type FormEvent, type ReactNode, useState } from "react";

export const ErrorNote = ({ error }: { error: Error | null }) =>
  error && (
    <p className="error" role="alert">
      {error.message}
    </p>
  );

export const excerpt = (text: string) => `“${text.length > 60 ? `${text.slice(0, 60).trimEnd()}…` : text}”`;

interface NameFormProps {
  label: string;
  action: string;
  pending: boolean;
  error: Error | null;
  onSubmit: (name: string) => Promise<unknown>;
  children?: ReactNode;
}

/** A one-field form that clears itself once the name is accepted. */
export function NameForm({ label, action, pending, error, onSubmit, children }: NameFormProps) {
  const [name, setName] = useState("");

  const submit = (event: FormEvent) => {
    event.preventDefault();
    onSubmit(name).then(
      () => setName(""),
      () => {}, // Shown through the error prop.
    );
  };

  return (
    <form className="name-form" onSubmit={submit}>
      <label>
        <span>{label}</span>
        <input value={name} onChange={(event) => setName(event.target.value)} required maxLength={200} />
      </label>
      {children}
      <button type="submit" disabled={pending}>
        {action}
      </button>
      <ErrorNote error={error} />
    </form>
  );
}

interface MoveButtonsProps<Destination> {
  up: Destination | null;
  down: Destination | null;
  disabled: boolean;
  onMove: (destination: Destination) => void;
}

export function MoveButtons<Destination>({ up, down, disabled, onMove }: MoveButtonsProps<Destination>) {
  return (
    <span className="move">
      <button
        type="button"
        className="quiet"
        aria-label="Move up"
        disabled={disabled || up === null}
        onClick={() => up !== null && onMove(up)}
      >
        ↑
      </button>
      <button
        type="button"
        className="quiet"
        aria-label="Move down"
        disabled={disabled || down === null}
        onClick={() => down !== null && onMove(down)}
      >
        ↓
      </button>
    </span>
  );
}

/** A value to take elsewhere, such as a link. It can also be selected by hand. */
export function CopyField({ label, value }: { label: string; value: string }) {
  const [copied, setCopied] = useState<string | null>(null);

  return (
    <div className="copy-field">
      <label>
        <span>{label}</span>
        <input readOnly value={value} onFocus={(event) => event.target.select()} />
      </label>
      <button
        type="button"
        onClick={() =>
          navigator.clipboard.writeText(value).then(
            () => setCopied(value),
            () => {}, // Not allowed by the browser. The text can still be selected.
          )
        }
      >
        {copied === value ? "Copied" : "Copy"}
      </button>
    </div>
  );
}

interface ConfirmButtonProps {
  action: string;
  subject: string;
  disabled: boolean;
  onConfirm: () => void;
}

/** Asks once more before something that cannot be undone. */
export function ConfirmButton({ action, subject, disabled, onConfirm }: ConfirmButtonProps) {
  const [asking, setAsking] = useState(false);
  if (!asking) {
    return (
      <button
        type="button"
        className="quiet"
        aria-label={`${action} ${subject}`}
        onClick={() => setAsking(true)}
      >
        {action}
      </button>
    );
  }
  return (
    <>
      <button type="button" disabled={disabled} onClick={onConfirm}>
        {action} {subject}
      </button>
      <button type="button" className="quiet" onClick={() => setAsking(false)}>
        Keep it
      </button>
    </>
  );
}
