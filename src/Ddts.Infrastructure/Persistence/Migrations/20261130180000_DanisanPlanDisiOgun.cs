using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Ddts.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class DanisanPlanDisiOgun : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "extra_meals",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false, defaultValueSql: "gen_random_uuid()"),
                    client_id = table.Column<Guid>(type: "uuid", nullable: false),
                    log_date = table.Column<DateOnly>(type: "date", nullable: false),
                    name = table.Column<string>(type: "character varying(100)", maxLength: 100, nullable: false),
                    energy_kcal = table.Column<decimal>(type: "numeric(6,1)", precision: 6, scale: 1, nullable: true),
                    note = table.Column<string>(type: "character varying(500)", maxLength: 500, nullable: true),
                    logged_at = table.Column<DateTime>(type: "timestamp with time zone", nullable: false, defaultValueSql: "now()")
                },
                constraints: table =>
                {
                    table.PrimaryKey("pk_extra_meals", x => x.id);
                    table.CheckConstraint("ck_extra_meals_energy", "energy_kcal BETWEEN 0 AND 5000");
                    table.ForeignKey(
                        name: "fk_extra_meals_clients_client_id",
                        column: x => x.client_id,
                        principalTable: "clients",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "ix_extra_meals_client_date",
                table: "extra_meals",
                columns: new[] { "client_id", "log_date" });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "extra_meals");
        }
    }
}
