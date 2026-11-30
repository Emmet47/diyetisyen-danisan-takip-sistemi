using Ddts.Application.Abstractions.Persistence;
using Ddts.Domain.MealLogs;
using Microsoft.EntityFrameworkCore;

namespace Ddts.Infrastructure.Persistence.Repositories;

/// <summary>IExtraMealRepository'nin EF Core uygulaması. Sorgular ix_extra_meals_client_date indeksini kullanır.</summary>
public sealed class EfExtraMealRepository(DdtsDbContext db) : IExtraMealRepository
{
    public async Task<IReadOnlyList<ExtraMeal>> ListAsync(
        Guid clientId, DateOnly from, DateOnly to, CancellationToken cancellationToken = default) =>
        await db.ExtraMeals
            .AsNoTracking()
            .Where(e => e.ClientId == clientId && e.LogDate >= from && e.LogDate <= to)
            .OrderBy(e => e.LogDate)
            .ThenBy(e => e.LoggedAt)
            .ToListAsync(cancellationToken);

    public Task<ExtraMeal?> GetAsync(Guid extraMealId, CancellationToken cancellationToken = default) =>
        db.ExtraMeals.SingleOrDefaultAsync(e => e.Id == extraMealId, cancellationToken);

    public void Add(ExtraMeal extraMeal) => db.ExtraMeals.Add(extraMeal);

    public void Remove(ExtraMeal extraMeal) => db.ExtraMeals.Remove(extraMeal);
}
