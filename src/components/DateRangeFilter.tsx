"use client";

// Filtro de rango de fechas (+ producto / responsable / marca, opcional) — sigue siendo un
// formulario GET nativo: al enviarlo, el navegador navega a la misma página con
// ?desde=...&hasta=...&producto=...&responsable=...&marca=... en la URL, y el Server
// Component vuelve a consultar Supabase ya filtrado. El multiselect de producto/responsable
// es un dropdown con checkboxes (Headless UI `Listbox`) en vez del <select multiple>
// nativo — cada opción elegida se refleja en un <input type="hidden"> con el mismo `name`,
// así que el submit del form sigue mandando un par name=value por cada una (lo mismo que
// mandaba el <select multiple>) y `page.tsx`/`searchParams` no necesitan ningún cambio.
// Marca es un único valor de un set chico y fijo (Saladix/Snacko/Yari/Pormás), así que
// alcanza con un <select> nativo de toda la vida, sin Listbox. Como usa estado de React
// (useState) para manejar la selección antes de enviar el form, este componente necesita
// JavaScript — a diferencia del resto del dashboard, que es todo Server Components.
import { useId, useState } from "react";
import { Listbox, ListboxButton, ListboxOption, ListboxOptions } from "@headlessui/react";

export type ProductOption = { id: number; name: string };
export type EmployeeOption = { id: number; full_name: string };

type Option = { id: number; label: string };

function CheckIcon({ className }: { className?: string }) {
  return (
    <svg viewBox="0 0 16 16" fill="none" className={className} aria-hidden="true">
      <path
        d="M3.5 8.5L6.5 11.5L12.5 4.5"
        stroke="currentColor"
        strokeWidth={2}
        strokeLinecap="round"
        strokeLinejoin="round"
      />
    </svg>
  );
}

function ChevronIcon({ className }: { className?: string }) {
  return (
    <svg viewBox="0 0 16 16" fill="none" className={className} aria-hidden="true">
      <path
        d="M4 6L8 10L12 6"
        stroke="currentColor"
        strokeWidth={1.75}
        strokeLinecap="round"
        strokeLinejoin="round"
      />
    </svg>
  );
}

// Dropdown multiselect reutilizable: muestra un resumen ("Todos" / una etiqueta / "N
// seleccionados") en el botón, y una lista con checkboxes al abrirlo. La selección se manda
// al form contenedor vía <input type="hidden"> — no necesita ningún cambio en el backend.
function MultiSelectField({
  name,
  label,
  options,
  initialIds,
  helpText,
}: {
  name: string;
  label: string;
  options: Option[];
  initialIds: number[];
  helpText?: string;
}) {
  const [selected, setSelected] = useState<number[]>(initialIds);
  const labelId = useId();

  const summary =
    selected.length === 0
      ? "Todos"
      : selected.length === 1
        ? (options.find((o) => o.id === selected[0])?.label ?? "1 seleccionado")
        : `${selected.length} seleccionados`;

  return (
    <div className="flex flex-col gap-1">
      <label id={labelId} className="text-xs font-medium text-zinc-500 dark:text-zinc-400">
        {label}
      </label>
      <Listbox value={selected} onChange={setSelected} multiple>
        <div className="relative min-w-[14rem]">
          <ListboxButton
            aria-labelledby={labelId}
            className="flex w-full items-center justify-between gap-2 rounded-lg border border-zinc-300 bg-white px-3 py-1.5 text-left text-sm text-zinc-900 data-[open]:border-sky-500 dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-100"
          >
            <span className={selected.length === 0 ? "text-zinc-500 dark:text-zinc-400" : ""}>
              {summary}
            </span>
            <ChevronIcon className="h-4 w-4 flex-none text-zinc-400 data-[open]:rotate-180" />
          </ListboxButton>
          <ListboxOptions
            anchor="bottom start"
            transition
            className="z-20 mt-1 max-h-60 w-[var(--button-width)] overflow-auto rounded-lg border border-zinc-200 bg-white py-1 text-sm shadow-lg transition duration-100 ease-out empty:invisible data-[closed]:scale-95 data-[closed]:opacity-0 dark:border-zinc-800 dark:bg-zinc-900"
          >
            {options.map((o) => (
              <ListboxOption
                key={o.id}
                value={o.id}
                className="flex cursor-pointer select-none items-center gap-2 px-3 py-1.5 text-zinc-800 data-[focus]:bg-sky-50 dark:text-zinc-200 dark:data-[focus]:bg-zinc-800"
              >
                {({ selected: isSelected }) => (
                  <>
                    <span
                      className={`flex h-4 w-4 flex-none items-center justify-center rounded border ${
                        isSelected
                          ? "border-sky-600 bg-sky-600 text-white"
                          : "border-zinc-300 dark:border-zinc-600"
                      }`}
                    >
                      {isSelected && <CheckIcon className="h-3 w-3" />}
                    </span>
                    <span className="truncate">{o.label}</span>
                  </>
                )}
              </ListboxOption>
            ))}
          </ListboxOptions>
        </div>
      </Listbox>
      {helpText && <span className="text-xs text-zinc-400">{helpText}</span>}
      {selected.map((id) => (
        <input key={id} type="hidden" name={name} value={id} />
      ))}
    </div>
  );
}

export function DateRangeFilter({
  basePath,
  desde,
  hasta,
  productoIds,
  productOptions,
  responsableIds,
  employeeOptions,
  marca,
  marcaOptions,
}: {
  basePath: string;
  desde: string | null;
  hasta: string | null;
  productoIds?: number[];
  productOptions?: ProductOption[];
  responsableIds?: number[];
  employeeOptions?: EmployeeOption[];
  marca?: string | null;
  marcaOptions?: string[];
}) {
  const hasFilter = Boolean(
    desde ||
      hasta ||
      (productoIds && productoIds.length > 0) ||
      (responsableIds && responsableIds.length > 0) ||
      marca
  );

  return (
    <form
      method="get"
      className="flex flex-wrap items-end gap-3 rounded-xl border border-zinc-200 bg-white p-4 dark:border-zinc-800 dark:bg-zinc-950"
    >
      <div className="flex flex-col gap-1">
        <label htmlFor="desde" className="text-xs font-medium text-zinc-500 dark:text-zinc-400">
          Desde
        </label>
        <input
          id="desde"
          type="date"
          name="desde"
          defaultValue={desde ?? ""}
          className="rounded-lg border border-zinc-300 bg-white px-3 py-1.5 text-sm text-zinc-900 dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-100"
        />
      </div>
      <div className="flex flex-col gap-1">
        <label htmlFor="hasta" className="text-xs font-medium text-zinc-500 dark:text-zinc-400">
          Hasta
        </label>
        <input
          id="hasta"
          type="date"
          name="hasta"
          defaultValue={hasta ?? ""}
          className="rounded-lg border border-zinc-300 bg-white px-3 py-1.5 text-sm text-zinc-900 dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-100"
        />
      </div>
      {productOptions && (
        <MultiSelectField
          name="producto"
          label="Producto (para Sal/Humedad por línea)"
          options={productOptions.map((p) => ({ id: p.id, label: p.name }))}
          initialIds={productoIds ?? []}
        />
      )}
      {employeeOptions && (
        <MultiSelectField
          name="responsable"
          label="Responsable"
          options={employeeOptions.map((e) => ({ id: e.id, label: e.full_name }))}
          initialIds={responsableIds ?? []}
        />
      )}
      {marcaOptions && (
        <div className="flex flex-col gap-1">
          <label htmlFor="marca" className="text-xs font-medium text-zinc-500 dark:text-zinc-400">
            Marca
          </label>
          <select
            id="marca"
            name="marca"
            defaultValue={marca ?? ""}
            className="rounded-lg border border-zinc-300 bg-white px-3 py-1.5 text-sm text-zinc-900 dark:border-zinc-700 dark:bg-zinc-900 dark:text-zinc-100"
          >
            <option value="">Todas</option>
            {marcaOptions.map((m) => (
              <option key={m} value={m}>
                {m}
              </option>
            ))}
          </select>
        </div>
      )}
      <button
        type="submit"
        className="rounded-lg bg-sky-600 px-4 py-1.5 text-sm font-medium text-white transition hover:bg-sky-700 dark:bg-sky-500 dark:hover:bg-sky-400"
      >
        Filtrar
      </button>
      {hasFilter && (
        <a
          href={basePath}
          className="text-sm font-medium text-zinc-500 underline-offset-2 hover:underline dark:text-zinc-400"
        >
          Limpiar filtro
        </a>
      )}
    </form>
  );
}
