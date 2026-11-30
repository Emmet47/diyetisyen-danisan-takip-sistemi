using Ddts.Application.Plans;
using Ddts.Domain.MealLogs;

namespace Ddts.Application.MealLogs;

/// <summary>Öğün kaydı girdisi (FR-G1): yayımlanmış plandaki öğün, gün (bugün ya da geçmiş), durum ve not.</summary>
public sealed record LogMealCommand(Guid MealId, DateOnly LogDate, MealLogStatus Status, string? Note);

/// <summary>Öğün kaydını güncelleme: durum ve not.</summary>
public sealed record UpdateMealLogCommand(MealLogStatus Status, string? Note);

public sealed record MealLogDto(
    Guid Id,
    Guid MealId,
    DateOnly LogDate,
    MealLogStatus Status,
    string? Note,
    bool HasPhoto,
    DateTime LoggedAt);

/// <summary>
/// Danışanın plan dışı eklediği yemek girdisi: gün (bugün ya da geçmiş), ad, isteğe bağlı enerji ve not.
/// Besin listesinden seçildiyse FoodItemId ve PortionCount da gelir; gram, enerji ve makrolar sunucuda hesaplanır.
/// </summary>
public sealed record AddExtraMealCommand(
    DateOnly LogDate,
    string Name,
    decimal? EnergyKcal,
    string? Note,
    Guid? FoodItemId = null,
    decimal? PortionCount = null);

/// <summary>
/// Plan dışı yemek. Hem danışanın mobil ekranında hem diyetisyenin karşılaştırmasında görünür. Besin listesinden
/// seçildiyse porsiyon adı/adedi, toplam gram ve makrolar da dolu gelir (yoksa null).
/// </summary>
public sealed record ExtraMealDto(
    Guid Id,
    DateOnly LogDate,
    string Name,
    decimal? EnergyKcal,
    string? Note,
    DateTime LoggedAt,
    string? PortionName = null,
    decimal? PortionCount = null,
    decimal? Grams = null,
    decimal? ProteinG = null,
    decimal? CarbsG = null,
    decimal? FatG = null);

/// <summary>Bugünün planlı öğünü ve (varsa) kaydı.</summary>
public sealed record TodayMealDto(MealDto Meal, MealLogDto? Log);

/// <summary>
/// Mobil "Bugün" ekranı (FR-E5, Şekil 5.5). Yayımlanmış plan yoksa PlanId boş, plan öğünleri boş;
/// plan dışı yemekler plan olmasa da döner.
/// </summary>
public sealed record TodayDto(
    DateOnly Date,
    Guid? PlanId,
    string? PlanTitle,
    IReadOnlyList<TodayMealDto> Meals,
    IReadOnlyList<ExtraMealDto> ExtraMeals);

/// <summary>
/// Planlanan öğün ve o gün için gerçekleşen kayıt (yoksa Log boş: kaydedilmemiş). Items: öğünde planlanan besinler
/// ve porsiyonları; Totals: planlanan öğünün tamamının enerji ve makroları.
/// </summary>
public sealed record ComparisonMealDto(
    Guid MealId,
    string Name,
    TimeOnly Time,
    MealLogDto? Log,
    IReadOnlyList<MealItemDto> Items,
    NutrientTotalsDto Totals);

/// <summary>Bir gün: planlanan öğünler ve danışanın o gün plan dışı eklediği yemekler.</summary>
public sealed record ComparisonDayDto(DateOnly Date, IReadOnlyList<ComparisonMealDto> Meals, IReadOnlyList<ExtraMealDto> ExtraMeals);

/// <summary>Planlanan–gerçekleşen öğünler, gün gün (FR-G3).</summary>
public sealed record MealComparisonDto(DateOnly From, DateOnly To, IReadOnlyList<ComparisonDayDto> Days);

/// <summary>10 dakika geçerli, imzalı fotoğraf bağlantısı (FR-G2).</summary>
public sealed record PhotoUrlDto(string Url, DateTime ExpiresAt);
