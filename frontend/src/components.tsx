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
