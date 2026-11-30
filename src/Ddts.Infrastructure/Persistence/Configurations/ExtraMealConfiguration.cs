using Ddts.Domain.Clients;
using Ddts.Domain.MealLogs;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace Ddts.Infrastructure.Persistence.Configurations;

/// <summary>extra_meals tablosu: danışanın plan dışı eklediği yemekler. Bir plan öğününe bağlı değildir.</summary>
internal sealed class ExtraMealConfiguration : IEntityTypeConfiguration<ExtraMeal>
{
    public void Configure(EntityTypeBuilder<ExtraMeal> builder)
    {
        builder.ToTable("extra_meals", table =>
        {
            table.HasCheckConstraint("ck_extra_meals_energy", "energy_kcal BETWEEN 0 AND 5000");
            table.HasCheckConstraint("ck_extra_meals_portion_complete", "num_nonnulls(portion_name, portion_count, grams, protein_g, carbs_g, fat_g) IN (0, 6)");
        });

        builder.HasKey(e => e.Id);
        builder.Property(e => e.Id).HasDefaultValueSql(SqlDefaults.NewUuid).ValueGeneratedNever();

        builder.HasOne<Client>().WithMany().HasForeignKey(e => e.ClientId).OnDelete(DeleteBehavior.Cascade);

        builder.Property(e => e.Name).HasMaxLength(ExtraMeal.MaxNameLength);
        builder.Property(e => e.EnergyKcal).HasPrecision(6, 1);
        builder.Property(e => e.Note).HasMaxLength(ExtraMeal.MaxNoteLength);
        builder.Property(e => e.PortionName).HasColumnName("portion_name").HasMaxLength(50);
        builder.Property(e => e.PortionCount).HasColumnName("portion_count").HasPrecision(6, 2);
        builder.Property(e => e.Grams).HasColumnName("grams").HasPrecision(7, 1);
        builder.Property(e => e.ProteinG).HasColumnName("protein_g").HasPrecision(6, 1);
        builder.Property(e => e.CarbsG).HasColumnName("carbs_g").HasPrecision(6, 1);
        builder.Property(e => e.FatG).HasColumnName("fat_g").HasPrecision(6, 1);
        builder.Property(e => e.LoggedAt).HasDefaultValueSql(SqlDefaults.Now);

        builder.HasIndex(e => new { e.ClientId, e.LogDate }).HasDatabaseName("ix_extra_meals_client_date");
    }
}
