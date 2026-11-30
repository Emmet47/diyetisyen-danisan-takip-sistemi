using Ddts.Domain.Common;

namespace Ddts.Domain.MealLogs;

/// <summary>
/// Danışanın besin veri tabanından seçtiği yemeğin porsiyon ayrıntısı (kayıt anındaki değerler; sonradan besin
/// değişse de bu kayıt değişmez). Diyetisyen "ne kadar yedi" sorusunu buradan görür.
/// </summary>
public sealed record ExtraMealPortion(
    string PortionName,
    decimal PortionCount,
    decimal Grams,
    decimal ProteinG,
    decimal CarbsG,
    decimal FatG);

/// <summary>
/// Danışanın planında olmayan, kendi eklediği yemek (plan dışı öğün). Planlı öğünlerin kaydından (MealLog) ayrıdır:
/// bir plan öğününe bağlı değildir, aynı gün istenildiği kadar eklenebilir. Diyetisyen bunu planlanan–gerçekleşen
/// karşılaştırmasında görür. Enerji isteğe bağlı ve danışanın tahminidir.
/// </summary>
public sealed class ExtraMeal
{
    public const int MaxNameLength = 100;
    public const int MaxNoteLength = 500;
    public const decimal MaxEnergyKcal = 5000m;

    private ExtraMeal()
    {
    }

    public ExtraMeal(
        Guid clientId,
        DateOnly logDate,
        string name,
        decimal? energyKcal,
        string? note,
        ExtraMealPortion? portion = null)
    {
        Id = Guid.CreateVersion7();
        ClientId = clientId;
        LogDate = logDate;
        Name = Guard.Required(name, MaxNameLength, "Yemek adı");
        EnergyKcal = Guard.InRange(energyKcal, 0m, MaxEnergyKcal, "Enerji (kcal)");
        Note = Guard.Optional(note, MaxNoteLength, "Not");
        LoggedAt = DateTime.UtcNow;

        if (portion is not null)
        {
            PortionName = Guard.Required(portion.PortionName, 50, "Porsiyon adı");
            PortionCount = Guard.InRange(portion.PortionCount, 0.01m, 100m, "Porsiyon adedi");
            Grams = Guard.InRange(portion.Grams, 0.1m, 100000m, "Gram");
            ProteinG = Guard.InRange(portion.ProteinG, 0m, 10000m, "Protein");
            CarbsG = Guard.InRange(portion.CarbsG, 0m, 10000m, "Karbonhidrat");
            FatG = Guard.InRange(portion.FatG, 0m, 10000m, "Yağ");
        }
    }

    public Guid Id { get; private set; }

    public Guid ClientId { get; private set; }

    public DateOnly LogDate { get; private set; }

    public string Name { get; private set; } = null!;

    /// <summary>Danışanın tahmini enerjisi (kcal); bilmiyorsa null.</summary>
    public decimal? EnergyKcal { get; private set; }

    public string? Note { get; private set; }

    /// <summary>Besin listesinden seçildiyse porsiyon adı ("1 adet"); elle yazıldıysa null (aşağıdaki altı alan birlikte dolu ya da boş).</summary>
    public string? PortionName { get; private set; }

    public decimal? PortionCount { get; private set; }

    /// <summary>Toplam gram (porsiyon adedi × porsiyon gramı).</summary>
    public decimal? Grams { get; private set; }

    public decimal? ProteinG { get; private set; }

    public decimal? CarbsG { get; private set; }

    public decimal? FatG { get; private set; }

    /// <summary>Kaydın oluşturulduğu an; veritabanı yazar (DEFAULT now()).</summary>
    public DateTime LoggedAt { get; private set; }
}
