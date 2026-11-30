import { useState } from 'react'
import { clientsApi } from '../api/clients'
import { energyApi } from '../api/energy'
import { mealLogsApi } from '../api/mealLogs'
import { measurementsApi } from '../api/measurements'
import { formulaNames, mealLogNames } from '../api/models'
import type { ClientSummary, ComparisonMeal, EnergyFormula, EnergyResult, ExtraMeal, MealLogStatus, Measurement, MeasurementInput } from '../api/models'
import { reportsApi } from '../api/reports'
import { dateKey, dateLabel, decimal, moveDate, shortTime } from '../format'
import { Trend } from './Overview'
import { Badge, Empty, Field, Message, Modal, Table, Title, Wait, useAction, useLoad, values } from '../ui'
import type { PageProps } from '../ui'

const twoDigits = (n: number) => decimal(n, 2)
function ClientPicker({ clients, clientId, change, disabled }: { clients: ClientSummary[]; clientId?: string; change: (id: string) => void; disabled: boolean }) {
  return <select aria-label="Danışan seç" value={clientId ?? ''} disabled={disabled} onChange={event => change(event.target.value)}>{!clients.length && <option value="">Danışan bulunamadı</option>}{clients.map(item => <option value={item.id} key={item.id}>{item.fullName}{item.isActive ? '' : ' (pasif)'}</option>)}</select>
}

type Mode = 'tracking' | 'journal' | 'energy'
type TrackingProps = PageProps & { mode: Mode }

const labels: Record<Mode, string> = { tracking: 'Ölçümler ve gelişim', journal: 'Öğün günlüğü', energy: 'Enerji hesabı' }
const captions: Record<Mode, string> = {
  tracking: 'Ölçümleri karşılaştır, plan uyumunu izle ve dönem raporunu PDF olarak indir.',
  journal: 'Planlanan öğünleri danışanın kayıtlarıyla gün gün karşılaştır.',
  energy: 'Son ölçümle bazal metabolizma, günlük ihtiyaç ve hedef enerjiyi hesapla.',
}

export default function Tracking(props: TrackingProps) {
  const clients = useLoad(() => clientsApi.list(), 'tracking-clients')
  if (!clients.data) return <><Title title={labels[props.mode]} /><Wait error={clients.error} reload={clients.reload} /></>
  return <TrackingContent {...props} clients={clients.data} />
}

function TrackingContent({ mode, clients }: TrackingProps & { clients: ClientSummary[] }) {
  const today = dateKey()
  const [selection, setSelection] = useState('')
  // Rapor ve günlük için varsayılan dönem: ölçümde son 30 gün, günlükte son 7 gün (API'nin varsayılanlarıyla aynı).
  const [from, setFrom] = useState(() => moveDate(today, mode === 'journal' ? -6 : -29))
  const [to, setTo] = useState(today)
  const client = clients.find(item => item.id === selection) ?? clients.find(item => item.isActive) ?? clients[0]
  function changeClient(id: string) { setSelection(id) }
  return <>
    <Title title={labels[mode]} subtitle={captions[mode]} />
    <section className="panel toolbar tracking-filters"><Field label="Danışan"><ClientPicker clientId={client?.id} clients={clients} change={changeClient} disabled={false} /></Field>
      {mode !== 'energy' && <>
        <Field label="Başlangıç"><input aria-label="Başlangıç tarihi" type="date" value={from} max={to} onChange={event => { if (event.target.value && event.target.value <= to) setFrom(event.target.value) }} /></Field>
        <Field label="Bitiş"><input aria-label="Bitiş tarihi" type="date" value={to} min={from} onChange={event => { if (event.target.value && event.target.value >= from) setTo(event.target.value) }} /></Field>
      </>}
    </section>
    {!client ? <Empty>Önce bir danışan ekle.</Empty>
      : mode === 'tracking' ? <MeasurementsView key={client.id} client={client} from={from} to={to} />
      : mode === 'journal' ? <JournalView key={client.id + from + to} client={client} from={from} to={to} />
      : <EnergyView key={client.id} client={client} />}
  </>
}

// ---- C. Ölçüm + K. Rapor (sd-6) ----
function MeasurementsView({ client, from, to }: { client: ClientSummary; from: string; to: string }) {
  const [edit, setEdit] = useState<Measurement | 'new' | null>(null)
  const history = useLoad(() => measurementsApi.list(client.id), 'measurements:' + client.id)
  const progress = useLoad(() => reportsApi.progress(client.id, { from, to }), 'progress:' + client.id + from + to)
  const action = useAction(() => { history.reload(); progress.reload() })
  const rows = history.data?.items ?? []
  const measurements = rows.filter(item => item.measuredOn >= from && item.measuredOn <= to)
  const latest = rows.at(-1)
  const report = progress.data

  async function saveMeasurement(input: MeasurementInput) {
    if (edit === 'new') await measurementsApi.add(client.id, input)
    else if (edit) await measurementsApi.update(client.id, edit.id, input)
    setEdit(null)
    history.reload(); progress.reload()
  }

  if (!history.data) return <Wait error={history.error} reload={history.reload} />
  return <>
    <div className="form-actions"><button className="button secondary" disabled={action.busy} onClick={() => void action.run(() => reportsApi.downloadPdf(client.id, { from, to }))}>PDF raporu indir</button><button className="button primary" disabled={action.busy} onClick={() => setEdit('new')}>＋ Ölçüm ekle</button></div>
    <Message>{action.error}</Message>
    <section className="panel padded"><div className="summary-grid">
      <div><span>Son kilo</span><strong>{latest ? twoDigits(latest.weightKg) + ' kg' : '—'}</strong></div>
      <div><span>Hedef kilo</span><strong>{history.data.targetWeightKg == null ? '—' : twoDigits(history.data.targetWeightKg) + ' kg'}</strong></div>
      <div><span>Hedefe kalan</span><strong>{history.data.remainingKg == null ? '—' : twoDigits(history.data.remainingKg) + ' kg'}</strong></div>
      <div><span>Plan uyumu</span><strong>{report?.adherencePercent == null ? '—' : '%' + decimal(report.adherencePercent)}</strong></div>
      <div><span>Öğün kayıt sıklığı</span><strong>{report ? '%' + decimal(report.logFrequencyPercent) : '—'}</strong></div>
    </div>
    {report && <p className="muted space-top">Dönemde {report.plannedMeals} planlı öğün: {report.eatenMeals} yedim, {report.partialMeals} kısmen, {report.skippedMeals} yemedim · {report.loggedDays}/{report.dayCount} gün kayıt var. Plan uyumu = (Yedim + 0,5 × Kısmen) ÷ planlı öğün × 100.</p>}
    {progress.error && <Message>{progress.error}</Message>}</section>
    <div className="overview-grid equal"><section className="panel padded"><h2>Kilo eğilimi</h2><Trend data={measurements.map(row => ({ date: row.measuredOn, value: row.weightKg }))} target={history.data.targetWeightKg ?? undefined} /></section><section className="panel padded"><h2>Bel çevresi eğilimi</h2><Trend unit="cm" data={measurements.map(row => ({ date: row.measuredOn, value: row.waistCm }))} /></section></div>
    <section className="panel"><header className="section-header"><h2>Ölçüm geçmişi</h2></header>
      <Table heads={['Tarih', 'Kilo', 'Değişim', 'Boy', 'Bel', 'Kalça', 'Yağ', 'Not', '']}>{measurements.map(row => <tr key={row.id}>
        <td>{dateLabel(row.measuredOn)}</td><td>{twoDigits(row.weightKg)} kg</td>
        <td>{row.weightChangeKg == null ? '—' : row.weightChangeKg.toLocaleString('tr-TR', { signDisplay: 'always', maximumFractionDigits: 2 }) + ' kg'}</td>
        <td>{twoDigits(row.heightCm)} cm</td><td>{twoDigits(row.waistCm)} cm</td>
        <td>{row.hipCm == null ? '—' : twoDigits(row.hipCm) + ' cm'}</td>
        <td>{row.bodyFatPercent == null ? '—' : '%' + twoDigits(row.bodyFatPercent)}</td><td>{row.note ?? '—'}</td>
        <td className="row-actions"><button className="text-button" disabled={action.busy} onClick={() => setEdit(row)}>Düzenle</button><button className="text-button danger-text" disabled={action.busy} onClick={() => {
          if (confirm('Ölçüm silinsin mi?')) void action.run(() => measurementsApi.remove(client.id, row.id))
        }}>Sil</button></td>
      </tr>)}</Table>{!measurements.length && <Empty>Bu dönemde ölçüm bulunamadı.</Empty>}</section>
    {edit && <MeasurementForm measurement={edit === 'new' ? undefined : edit} lastHeight={latest?.heightCm} close={() => setEdit(null)} save={saveMeasurement} />}
  </>
}

const measurementFields = [
  ['weightKg', 'Kilo (kg)', 20, 350, true],
  ['heightCm', 'Boy (cm)', 100, 250, true],
  ['waistCm', 'Bel (cm)', 30, 250, true],
  ['hipCm', 'Kalça (cm)', 30, 250, false],
  ['bodyFatPercent', 'Yağ oranı (%)', 2, 75, false],
] as const

/** Yeni ölçümde boy, en son girilen ölçümden hazır gelir; istenirse değiştirilir. */
function MeasurementForm({ measurement, lastHeight, close, save }: { measurement?: Measurement; lastHeight?: number; close: () => void; save: (input: MeasurementInput) => Promise<void> }) {
  const action = useAction()
  return <Modal title={measurement ? 'Ölçümü düzenle' : 'Yeni ölçüm'} close={() => { if (!action.busy) close() }}><form className="form" onSubmit={event => {
    const data = values(event)
    void action.run(() => save({
      measuredOn: data.measuredOn, weightKg: Number(data.weightKg), heightCm: Number(data.heightCm), waistCm: Number(data.waistCm),
      hipCm: data.hipCm ? Number(data.hipCm) : null, bodyFatPercent: data.bodyFatPercent ? Number(data.bodyFatPercent) : null,
      note: data.note.trim() || null,
    }))
  }}>
    <Field label="Ölçüm tarihi"><input name="measuredOn" type="date" max={dateKey()} defaultValue={measurement?.measuredOn ?? dateKey()} required /></Field>
    <div className="form-grid">{measurementFields.map(([name, label, min, max, required]) => (
      <Field label={label} key={name}><input name={name} type="number" step="any" min={min} max={max} defaultValue={measurement?.[name] ?? (name === 'heightCm' ? lastHeight : undefined)} required={required} /></Field>
    ))}</div>
    <Field label="Not"><textarea name="note" maxLength={300} defaultValue={measurement?.note ?? ''} /></Field>
    <p className="muted">Aynı gün için tek ölçüm girilir; o gün ölçüm varsa onu düzenle.</p>
    <Message>{action.error}</Message><div className="form-actions"><button className="button primary" disabled={action.busy}>{action.busy ? 'Kaydediliyor…' : 'Kaydet'}</button></div>
  </form></Modal>
}

// ---- G. Planlanan–gerçekleşen öğünler (FR-G3) ve fotoğraf (sd-5) ----
/** Kaydedilen öğünün tahmini payı: Yedim = tamamı, Kısmen = yarısı, Yemedim = hiç (FR-K3'teki plan uyumuyla aynı ağırlık). */
const mealShare = (status: MealLogStatus) => status === 'Eaten' ? 1 : status === 'Partial' ? 0.5 : 0

/** Bir satıra tıklayınca açılan ayrıntı: planlı öğün ya da plan dışı yemek. */
type Detail = { kind: 'planned'; date: string; meal: ComparisonMeal } | { kind: 'extra'; date: string; extra: ExtraMeal }

/** Planlanan öğünün besinleri, porsiyonları ve değerleri; üstte danışanın kaydı. */
function PlannedDetail({ meal, busy, openPhoto }: { meal: ComparisonMeal; busy: boolean; openPhoto: (logId: string) => void }) {
  const log = meal.log
  const nameOf = (id: string | null) => meal.items.find(item => item.id === id)?.foodName ?? ''
  return <>
    <div className="summary-grid">
      <div><span>Saat</span><strong>{shortTime(meal.time)}</strong></div>
      <div><span>Danışanın kaydı</span><strong>{log ? mealLogNames[log.status] : 'Kayıt yok'}</strong></div>
      <div><span>Tahmini alınan</span><strong>{log ? '≈ ' + decimal(meal.totals.energyKcal * mealShare(log.status), 0) + ' kcal' : '—'}</strong></div>
      <div><span>Planlanan</span><strong>{decimal(meal.totals.energyKcal, 0)} kcal</strong></div>
    </div>
    {log?.note && <p className="space-top"><strong>Danışanın notu:</strong> {log.note}</p>}
    {log?.hasPhoto && <p className="space-top"><button className="button secondary" disabled={busy} onClick={() => openPhoto(log.id)}>Öğün fotoğrafını aç</button></p>}
    <h3 className="space-top">Planlanan besinler</h3>
    <Table heads={['Besin', 'Porsiyon', 'Gram', 'Enerji', 'Karbonhidrat', 'Protein', 'Yağ']}>
      {meal.items.map(item => <tr key={item.id} className={item.isAlternative ? 'alt-row' : undefined}>
        <td>{item.foodName}{item.isAlternative && ' (' + nameOf(item.alternativeToItemId) + ' yerine)'}</td>
        <td>{decimal(item.portionCount, 2)} × {item.portionName}</td><td>{decimal(item.grams)} g</td>
        <td>{decimal(item.totals.energyKcal, 0)} kcal</td><td>{decimal(item.totals.carbsG)} g</td><td>{decimal(item.totals.proteinG)} g</td><td>{decimal(item.totals.fatG)} g</td>
      </tr>)}
      <tr className="day-total"><td colSpan={3}><strong>Öğün toplamı</strong></td><td><strong>{decimal(meal.totals.energyKcal, 0)} kcal</strong></td><td>{decimal(meal.totals.carbsG)} g</td><td>{decimal(meal.totals.proteinG)} g</td><td>{decimal(meal.totals.fatG)} g</td></tr>
    </Table>
    <p className="muted padded">Alternatif satırlar ana besin yerine seçilebilir; toplama ana satırlarla birlikte sayılır. "Tahmini alınan": Yedim = tamamı, Kısmen yedim = yarısı, Yemedim = hiç.</p>
  </>
}

/** Plan dışı yemeğin ayrıntısı: besin listesinden seçildiyse porsiyon, gram ve makrolar. */
function ExtraDetail({ extra }: { extra: ExtraMeal }) {
  const picked = extra.portionName !== null && extra.portionCount !== null && extra.grams !== null
  const grams = (value: number | null) => value === null ? '—' : decimal(value) + ' g'
  return <>
    <div className="summary-grid">
      <div><span>Porsiyon</span><strong>{picked ? decimal(extra.portionCount!, 2) + ' × ' + extra.portionName : '—'}</strong></div>
      <div><span>Toplam gram</span><strong>{grams(extra.grams)}</strong></div>
      <div><span>Enerji</span><strong>{extra.energyKcal === null ? '—' : decimal(extra.energyKcal, 0) + ' kcal'}</strong></div>
      <div><span>Karbonhidrat</span><strong>{grams(extra.carbsG)}</strong></div>
      <div><span>Protein</span><strong>{grams(extra.proteinG)}</strong></div>
      <div><span>Yağ</span><strong>{grams(extra.fatG)}</strong></div>
    </div>
    {extra.note && <p className="space-top"><strong>Danışanın notu:</strong> {extra.note}</p>}
    <p className="muted space-top">Eklenme: {new Date(extra.loggedAt).toLocaleString('tr-TR', { timeZone: 'Europe/Istanbul' })}. {picked ? 'Değerler danışanın seçtiği besinden ve porsiyon adedinden hesaplandı.' : 'Danışan besin listesinden seçmeden elle yazdı; porsiyon ve makrolar bilinmiyor, kcal danışanın tahminidir.'}</p>
  </>
}

/** Günün tahmini toplamı: planlı öğünlerin payı + plan dışı yemekler (makro yalnızca besin listesinden seçilenlerde bilinir). */
function dayIntake(meals: ComparisonMeal[], extras: ExtraMeal[]) {
  const total = { plannedKcal: 0, kcal: 0, extraKcal: 0, carbsG: 0, proteinG: 0, fatG: 0 }
  for (const meal of meals) {
    const share = meal.log ? mealShare(meal.log.status) : 0
    total.plannedKcal += meal.totals.energyKcal
    total.kcal += meal.totals.energyKcal * share
    total.carbsG += meal.totals.carbsG * share
    total.proteinG += meal.totals.proteinG * share
    total.fatG += meal.totals.fatG * share
  }
  for (const extra of extras) {
    total.extraKcal += extra.energyKcal ?? 0
    total.kcal += extra.energyKcal ?? 0
    total.carbsG += extra.carbsG ?? 0
    total.proteinG += extra.proteinG ?? 0
    total.fatG += extra.fatG ?? 0
  }
  return total
}
function JournalView({ client, from, to }: { client: ClientSummary; from: string; to: string }) {
  const comparison = useLoad(() => mealLogsApi.comparison(client.id, { from, to }), 'journal:' + client.id + from + to)
  const action = useAction()
  /** Her gün: önce planlanan öğünler, sonra danışanın plan dışı eklediği yemekler, en sonda gün toplamı. */
  const rows = comparison.data?.days.flatMap(day => {
    const extras = day.extraMeals ?? []
    const total = dayIntake(day.meals, extras)
    return [
      ...day.meals.map(meal => ({ kind: 'planned' as const, date: day.date, ...meal })),
      ...extras.map(extra => ({ kind: 'extra' as const, date: day.date, extra })),
      ...(day.meals.some(meal => meal.log) || extras.length ? [{ kind: 'total' as const, date: day.date, total }] : []),
    ]
  }) ?? []
  const [photo, setPhoto] = useState<{ url: string; title: string; broken?: boolean } | null>(null)
  const [detail, setDetail] = useState<Detail | null>(null)
  /** Fotoğraf 10 dakikalık imzalı bağlantıyla açılır; yeni sekme yerine panelde pencere olarak gösterilir. */
  function openPhoto(logId: string, title: string) {
    void action.run(async () => {
      const result = await mealLogsApi.photoUrl(logId)
      setPhoto({ url: result.url, title })
    })
  }
  if (!comparison.data) return <Wait error={comparison.error} reload={comparison.reload} />
  return <section className="panel"><header className="section-header"><div><h2>{client.fullName}</h2><p className="muted">{dateLabel(comparison.data.from)} – {dateLabel(comparison.data.to)} · en fazla 31 gün</p></div></header>
    <Message>{action.error}</Message>
    <Table heads={['Tarih', 'Planlanan öğün', 'Gerçekleşen', 'Not', 'Fotoğraf']}>{rows.map(row => row.kind === 'total'
      ? <tr key={'total:' + row.date} className="day-total"><td>{dateLabel(row.date)}</td><td colSpan={4}><strong>Gün toplamı</strong> · Planlanan {decimal(row.total.plannedKcal, 0)} kcal · Tahmini alınan <strong>{decimal(row.total.kcal, 0)} kcal</strong>{row.total.extraKcal > 0 && ' (plan dışı ' + decimal(row.total.extraKcal, 0) + ' kcal dahil)'} · K {decimal(row.total.carbsG)} g · P {decimal(row.total.proteinG)} g · Y {decimal(row.total.fatG)} g</td></tr>
      : row.kind === 'extra'
      ? <tr key={'extra:' + row.extra.id} className="clickable" onClick={() => setDetail({ kind: 'extra', date: row.date, extra: row.extra })}>
        <td>{dateLabel(row.date)}</td>
        <td><button type="button" className="text-button">{row.extra.name}</button><div className="meal-detail">Plan dışı · ayrıntı için tıkla</div></td>
        <td><Badge tone="amber">Plan dışı</Badge>{row.extra.energyKcal !== null && <div className="meal-detail">{decimal(row.extra.energyKcal, 0)} kcal</div>}</td><td>{row.extra.note || '—'}</td><td>—</td>
      </tr>
      : <tr key={row.date + row.mealId} className="clickable" onClick={() => setDetail({ kind: 'planned', date: row.date, meal: row })}>
      <td>{dateLabel(row.date)}</td>
      <td><button type="button" className="text-button">{row.name} · {shortTime(row.time)}</button><div className="meal-detail">{row.items.filter(item => !item.isAlternative).length} besin · {decimal(row.totals.energyKcal, 0)} kcal planlandı · ayrıntı için tıkla</div></td>
      <td><Badge tone={row.log?.status === 'Eaten' ? 'green' : row.log?.status === 'Partial' ? 'amber' : 'gray'}>{row.log ? mealLogNames[row.log.status] : 'Kayıt yok'}</Badge>{row.log && <div className="meal-detail">≈ {decimal(row.totals.energyKcal * mealShare(row.log.status), 0)} kcal alındı</div>}</td>
      <td>{row.log?.note || '—'}</td>
      <td>{row.log?.hasPhoto ? <button className="text-button" disabled={action.busy} onClick={event => { event.stopPropagation(); openPhoto(row.log!.id, dateLabel(row.date) + ' · ' + row.name) }}>Fotoğrafı aç</button> : '—'}</td>
    </tr>)}</Table>{!rows.length && <Empty>Seçili dönemde yayımlanmış plandan planlanmış öğün ya da plan dışı yemek bulunamadı.</Empty>}
    <p className="muted padded">Bir öğüne ya da yemeğe tıklayınca ayrıntısı (besinler, porsiyon, gram, makrolar) açılır. "Plan dışı": danışanın mobilde planında olmayan, kendi eklediği yemek. "Alınan" değerler tahminidir (Kısmen yedim = yarısı). Fotoğraf bağlantısı 10 dakika geçerlidir; süresi dolunca yeniden aç.</p>
    {detail && <Modal wide title={dateLabel(detail.date) + ' · ' + (detail.kind === 'planned' ? detail.meal.name : detail.extra.name + ' (plan dışı)')} close={() => setDetail(null)}>
      {detail.kind === 'planned'
        ? <PlannedDetail meal={detail.meal} busy={action.busy} openPhoto={logId => openPhoto(logId, dateLabel(detail.date) + ' · ' + detail.meal.name)} />
        : <ExtraDetail extra={detail.extra} />}
    </Modal>}
    {photo && <Modal title={photo.title} close={() => setPhoto(null)}>{photo.broken ? <Message>Fotoğraf yüklenemedi. Bağlantının süresi dolmuş olabilir ya da fotoğraf deposuna (STORAGE_PUBLIC_URL) bu bilgisayardan ulaşılamıyor.</Message> : <img className="photo-view" src={photo.url} alt={photo.title + ' öğün fotoğrafı'} onError={() => setPhoto({ ...photo, broken: true })} />}</Modal>}
  </section>
}

// ---- H. Enerji (Strategy) ----
function EnergyView({ client }: { client: ClientSummary }) {
  const [result, setResult] = useState<EnergyResult | null>(null)
  const action = useAction()
  return <section className="panel padded"><h2>Hesaplama parametreleri</h2><form className="form" onSubmit={event => {
    const inputs = values(event)
    void action.run(async () => setResult(await energyApi.calculate({ clientId: client.id, formula: inputs.formula as EnergyFormula, activityFactor: Number(inputs.activity), adjustmentKcal: Number(inputs.adjustment) })))
  }}><div className="form-grid"><Field label="Formül"><select name="formula">{Object.entries(formulaNames).map(([value, label]) => <option key={value} value={value}>{label}</option>)}</select></Field><Field label="Aktivite katsayısı (1,2–1,9)"><input name="activity" type="number" min="1.2" max="1.9" step=".01" defaultValue="1.55" required /></Field><Field label="Hedef düzeltmesi (kcal, ±1500)"><input name="adjustment" type="number" min="-1500" max="1500" defaultValue="0" required /></Field></div><div><button className="button primary" disabled={action.busy}>Hesapla</button></div></form>
    <Message>{action.error}</Message>
    {result && <><p className="muted space-top">{formulaNames[result.formula]} · Son ölçüm: {decimal(result.input.weightKg)} kg, {decimal(result.input.heightCm)} cm · {result.input.ageYears} yaş</p><div className="summary-grid space-top">{([['Bazal metabolizma (BMH)', result.bmrKcal], ['Günlük ihtiyaç', result.dailyNeedKcal], ['Hedef enerji', result.targetKcal]] as const).map(([name, amount]) => <div key={name}><span>{name}</span><strong>{decimal(amount)} kcal</strong></div>)}</div></>}
    <p className="muted space-top">{result?.disclaimer ?? 'Hesaplamalar tahminidir, profesyonel değerlendirme yerine geçmez.'}</p></section>
}
