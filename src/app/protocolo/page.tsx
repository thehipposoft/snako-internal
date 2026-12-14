import type { Metadata } from "next";
import Image from "next/image";
import Link from "next/link";
import { Suspense } from "react";
import { io } from "next/cache";
import { supabaseServer } from "@/lib/supabase/server";
import { DateRangeFilter } from "@/components/DateRangeFilter";
import { formatFechaARG } from "@/lib/format";

export const metadata: Metadata = {
  title: "Protocolos por lote",
};

type LotSummary = {
  lot_reference: string;
  product_name: string | null;
  fecha_desde: string;
  fecha_hasta: string;
  controles: number;
  marca: string | null;
};

// Marcas reales del catálogo (ver product.brand, backfillada en
// 022_filtro_por_marca.sql) — Snacko en la reunión del 2026-12-11 pidió filtrar por
// "Snaco"/"Saladix", pero el catálogo tiene además Yari y Pormás; se muestran las 4
// para no dejar lotes fuera del filtro.
const MARCAS = ["Saladix", "Snacko", "Yari", "Pormás"] as const;

function sanitizeMarca(value: string | undefined): string | null {
  if (!value) return null;
  return (MARCAS as readonly string[]).includes(value) ? value : null;
}

// Solo deja pasar fechas con forma YYYY-MM-DD (lo que manda un <input type="date">) —
// cualquier otra cosa en el query string se ignora en vez de romper la consulta a Supabase.
function sanitizeDate(value: string | undefined): string | null {
  if (!value) return null;
  return /^\d{4}-\d{2}-\d{2}$/.test(value) ? value : null;
}

// Fecha (YYYY-MM-DD) de hace 7 días, usada como "desde" por defecto cuando no hay ningún
// filtro de fecha explícito en la URL (pedido de Snacko: ver de entrada solo la última
// semana, sin perder la posibilidad de mirar más atrás con el filtro de fechas de siempre).
// `await io()` antes de leer la hora: con cacheComponents, Next exige marcar que el valor
// cambia en cada request (si no, lo congelaría en el shell estático).
async function sevenDaysAgoISO(): Promise<string> {
  await io();
  const d = new Date();
  d.setUTCDate(d.getUTCDate() - 7);
  return d.toISOString().slice(0, 10);
}

async function getLots(
  desde: string | null,
  hasta: string | null,
  marca: string | null
): Promise<LotSummary[]> {
  const supabase = supabaseServer();
  let query = supabase
    .from("lot_summary")
    .select("lot_reference, product_name, fecha_desde, fecha_hasta, controles, marca")
    .order("fecha_desde", { ascending: false });

  // Filtro por solapamiento de rango: un lote entra si su ventana [fecha_desde, fecha_hasta]
  // se solapa con [desde, hasta] — no hace falta una función SQL nueva, lot_summary ya es una
  // vista consultable directamente con filtros de PostgREST.
  if (desde) query = query.gte("fecha_hasta", desde);
  if (hasta) query = query.lte("fecha_desde", hasta);
  if (marca) query = query.eq("marca", marca);

  const { data, error } = await query;

  if (error) {
    throw new Error(`No se pudo leer lot_summary: ${error.message}`);
  }

  return data ?? [];
}

async function LotList({
  desde,
  hasta,
  marca,
}: {
  desde: string | null;
  hasta: string | null;
  marca: string | null;
}) {
  const lots = await getLots(desde, hasta, marca);

  return (
    <div className="flex flex-col gap-3">
      {lots.map((lot) => (
        <Link
          key={lot.lot_reference}
          href={`/protocolo/${encodeURIComponent(lot.lot_reference)}`}
          className="flex items-center justify-between rounded-xl border border-zinc-200 bg-white p-4 transition hover:border-sky-400 dark:border-zinc-800 dark:bg-zinc-950"
        >
          <div>
            <p className="font-mono text-sm text-zinc-500 dark:text-zinc-400">
              {lot.lot_reference}
            </p>
            <p className="font-medium text-zinc-950 dark:text-zinc-50">
              {lot.product_name ?? "Producto sin asignar"}
            </p>
            <p className="text-sm text-zinc-500 dark:text-zinc-400">
              {formatFechaARG(lot.fecha_desde)} — {formatFechaARG(lot.fecha_hasta)} · {lot.controles} controles
            </p>
          </div>
          <span className="text-sky-700 dark:text-sky-400">Ver protocolo →</span>
        </Link>
      ))}
      {lots.length === 0 && (
        <p className="rounded-xl border border-dashed border-zinc-300 p-6 text-center text-zinc-500 dark:border-zinc-700">
          No hay lotes para el período seleccionado.
        </p>
      )}
    </div>
  );
}

function LotListSkeleton() {
  return (
    <div className="flex flex-col gap-3">
      {Array.from({ length: 3 }).map((_, i) => (
        <div key={i} className="h-20 animate-pulse rounded-xl bg-zinc-100 dark:bg-zinc-900" />
      ))}
    </div>
  );
}

type SearchParams = Promise<{ desde?: string; hasta?: string; todo?: string; marca?: string }>;

// searchParams se lee dentro de <Suspense> para que el resto de la página
// se prerenderice como shell estático (cacheComponents).
async function FilteredLotList({ searchParams }: { searchParams: SearchParams }) {
  const params = await searchParams;
  const verTodo = params.todo === "1";
  const explicitDesde = sanitizeDate(params.desde);
  const explicitHasta = sanitizeDate(params.hasta);
  // Sin filtro de fecha explícito (ni el flag ?todo=1 para ver todo el historial), mostramos
  // por defecto solo los lotes de los últimos 7 días — el filtro de fechas de siempre sigue
  // disponible para mirar más atrás, ej. trazabilidad (pedido de Snacko, reunión 2026-12-11).
  const usandoDefault = !explicitDesde && !explicitHasta && !verTodo;
  const desde = usandoDefault ? await sevenDaysAgoISO() : explicitDesde;
  const hasta = explicitHasta;
  const marca = sanitizeMarca(params.marca);

  return (
    <>
      <DateRangeFilter
        basePath="/protocolo"
        desde={desde}
        hasta={hasta}
        marca={marca}
        marcaOptions={[...MARCAS]}
      />
      {usandoDefault && (
        <p className="text-xs text-zinc-400">
          Mostrando los lotes de los últimos 7 días (desde el {formatFechaARG(desde)}).{" "}
          <a
            href="/protocolo?todo=1"
            className="font-medium text-sky-700 underline-offset-2 hover:underline dark:text-sky-400"
          >
            Ver todo el historial
          </a>
        </p>
      )}

      <Suspense key={`${desde ?? ""}_${hasta ?? ""}_${marca ?? ""}`} fallback={<LotListSkeleton />}>
        <LotList desde={desde} hasta={hasta} marca={marca} />
      </Suspense>
    </>
  );
}

export default function ProtocoloIndexPage({ searchParams }: { searchParams: SearchParams }) {
  return (
    <div className="min-h-screen bg-zinc-50 font-sans dark:bg-black">
      <div className="h-1 w-full bg-gradient-to-r from-[#FDCE00] via-[#1C8FD6] to-[#E2231A]" />
      <main className="mx-auto flex w-full max-w-3xl flex-col gap-8 px-6 py-16 sm:px-10">
        <header className="flex flex-col gap-2">
          <Link href="/" className="text-sm text-sky-700 dark:text-sky-400">
            ← Panel general
          </Link>
          <div className="flex items-center gap-2">
            <Image
              src="/logo-snacko.png"
              alt="Snacko"
              width={192}
              height={103}
              className="h-8 w-auto"
            />
            <p className="text-sm font-medium uppercase tracking-wide text-sky-700 dark:text-sky-400">
              Automations
            </p>
          </div>
          <h1 className="text-3xl font-semibold tracking-tight text-zinc-950 dark:text-zinc-50">
            Protocolos por lote
          </h1>
          <p className="text-zinc-600 dark:text-zinc-400">
            Lotes con controles cargados. Los datos de abajo son de ejemplo (sintéticos) hasta
            conectar las planillas reales.
          </p>
        </header>

        <Suspense fallback={<LotListSkeleton />}>
          <FilteredLotList searchParams={searchParams} />
        </Suspense>
      </main>
    </div>
  );
}
