using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Ddts.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class PlanDisiYemekAyrintisi : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<decimal>(
                name: "carbs_g",
                table: "extra_meals",
                type: "numeric(6,1)",
                precision: 6,
                scale: 1,
                nullable: true);

            migrationBuilder.AddColumn<decimal>(
                name: "fat_g",
                table: "extra_meals",
                type: "numeric(6,1)",
                precision: 6,
                scale: 1,
                nullable: true);

            migrationBuilder.AddColumn<decimal>(
                name: "grams",
                table: "extra_meals",
                type: "numeric(7,1)",
                precision: 7,
                scale: 1,
                nullable: true);

            migrationBuilder.AddColumn<decimal>(
                name: "portion_count",
                table: "extra_meals",
                type: "numeric(6,2)",
                precision: 6,
                scale: 2,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "portion_name",
                table: "extra_meals",
                type: "character varying(50)",
                maxLength: 50,
                nullable: true);

            migrationBuilder.AddColumn<decimal>(
                name: "protein_g",
                table: "extra_meals",
                type: "numeric(6,1)",
                precision: 6,
                scale: 1,
                nullable: true);

            migrationBuilder.AddCheckConstraint(
                name: "ck_extra_meals_portion_complete",
                table: "extra_meals",
                sql: "num_nonnulls(portion_name, portion_count, grams, protein_g, carbs_g, fat_g) IN (0, 6)");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropCheckConstraint(
                name: "ck_extra_meals_portion_complete",
                table: "extra_meals");

            migrationBuilder.DropColumn(
                name: "carbs_g",
                table: "extra_meals");

            migrationBuilder.DropColumn(
                name: "fat_g",
                table: "extra_meals");

            migrationBuilder.DropColumn(
                name: "grams",
                table: "extra_meals");

            migrationBuilder.DropColumn(
                name: "portion_count",
                table: "extra_meals");

            migrationBuilder.DropColumn(
                name: "portion_name",
                table: "extra_meals");

            migrationBuilder.DropColumn(
                name: "protein_g",
                table: "extra_meals");
        }
    }
}
