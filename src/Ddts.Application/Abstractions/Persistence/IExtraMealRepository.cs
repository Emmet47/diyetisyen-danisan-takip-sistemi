using Ddts.Domain.MealLogs;

namespace Ddts.Application.Abstractions.Persistence;

/// <summary>
/// Danışanın plan dışı yemekleri (FR-G1'e ek). Tabloda diyetisyen sütunu yok: servis önce danışanın sahipliğini
/// IClientRepository ile doğrular (diyetisyen) ya da kaydın token'daki danışana ait olduğuna bakar (danışan).
/// </summary>
public interface IExtraMealRepository
{
    /// <summary>Tarih aralığındaki kayıtlar (iki uç dahil), eskiden yeniye.</summary>
    Task<IReadOnlyList<ExtraMeal>> ListAsync(Guid clientId, DateOnly from, DateOnly to, CancellationToken cancellationToken = default);

    Task<ExtraMeal?> GetAsync(Guid extraMealId, CancellationToken cancellationToken = default);

    void Add(ExtraMeal extraMeal);

    void Remove(ExtraMeal extraMeal);
}
