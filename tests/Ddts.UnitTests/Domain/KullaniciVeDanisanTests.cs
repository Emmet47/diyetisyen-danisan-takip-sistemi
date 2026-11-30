using Ddts.Domain.Auditing;
using Ddts.Domain.Clients;
using Ddts.Domain.Common;
using Ddts.Domain.MealLogs;
using Ddts.Domain.Measurements;
using Ddts.Domain.Notifications;
using Ddts.Domain.Users;

namespace Ddts.UnitTests.Domain;

/// <summary>Kullanıcı hesabı, danışan profili, bildirim izinleri (UT-11), ölçüm, öğün fotoğrafı (UT-10) ve plan dışı yemek (UT-14).</summary>
public sealed class KullaniciVeDanisanTests
{
    [Fact]
    public void E_posta_kucuk_harfle_ve_bosluksuz_saklanir()
    {
        var kullanici = new User("  Ayse.Dyt@Ornek.Test ", UserRole.Dietitian);

        Assert.Equal("ayse.dyt@ornek.test", kullanici.Email);
        Assert.True(kullanici.IsActive);
        Assert.Null(kullanici.PasswordHash);
        Assert.Throws<DomainException>(() => new User("gecersiz", UserRole.Client));
    }

    [Fact]
    public void Sifirlama_baglantisi_suresi_icinde_gecerli_parola_degisince_gecersiz()
    {
        var kullanici = new User("danisan.a@ornek.test", UserRole.Client);
        kullanici.StartPasswordReset("token-hash", TestVerisi.Simdi.AddHours(1));

        Assert.True(kullanici.IsResetTokenValid("token-hash", TestVerisi.Simdi));
        Assert.False(kullanici.IsResetTokenValid("baska-hash", TestVerisi.Simdi));
        Assert.False(kullanici.IsResetTokenValid("token-hash", TestVerisi.Simdi.AddHours(2)));

        kullanici.SetPassword("parola-hash");

        Assert.Equal("parola-hash", kullanici.PasswordHash);
        Assert.False(kullanici.IsResetTokenValid("token-hash", TestVerisi.Simdi));
    }

    [Fact]
    public void Yeni_danisanda_butun_bildirim_izinleri_acik()
    {
        var danisan = TestVerisi.Danisan(TestVerisi.Diyetisyen());

        Assert.True(danisan.IsActive);
        Assert.Equal(NotificationSettings.AllEnabled, danisan.Notifications);
        Assert.All(Enum.GetValues<NotificationType>(), tur => Assert.True(danisan.AllowsNotification(tur)));
    }

    [Fact]
    public void Yas_dogum_gunu_gelmediyse_bir_eksik_hesaplanir()
    {
        var danisan = TestVerisi.Danisan(TestVerisi.Diyetisyen());   // doğum: 1 Ocak 1995

        Assert.Equal(31, danisan.AgeOn(new DateOnly(2026, 12, 1)));
        Assert.Equal(30, danisan.AgeOn(new DateOnly(2025, 12, 31)));
        Assert.Equal(31, danisan.AgeOn(new DateOnly(2026, 1, 1)));
    }

    [Fact]
    public void Profil_guncellenir_hedef_kilo_sinir_disinda_olamaz()
    {
        var danisan = TestVerisi.Danisan(TestVerisi.Diyetisyen());

        danisan.UpdateProfile(new ClientProfile("Yeni Ad", "05550000000", GoalType.Maintain, 60m, "Vejetaryen", null));

        Assert.Equal("Yeni Ad", danisan.FullName);
        Assert.Equal(GoalType.Maintain, danisan.GoalType);
        Assert.Null(danisan.GetRestriction(Guid.NewGuid()));
        Assert.Throws<DomainException>(() =>
            danisan.UpdateProfile(new ClientProfile("Yeni Ad", null, GoalType.Maintain, 10m, null, null)));
    }

    [Fact]
    public void Dogum_tarihi_gelecekte_olamaz()
    {
        var diyetisyen = TestVerisi.Diyetisyen();
        var profil = new ClientProfile("Deneme Danışan", null, GoalType.Maintain, null, null, null);

        Assert.Throws<DomainException>(() =>
            new Client(diyetisyen.Id, Guid.NewGuid(), profil, new DateOnly(2027, 1, 1), Sex.Female, TestVerisi.Simdi));
        Assert.Throws<DomainException>(() =>
            new Client(diyetisyen.Id, Guid.NewGuid(), profil, new DateOnly(1899, 12, 31), Sex.Female, TestVerisi.Simdi));
    }

    [Fact]
    public void Pasif_danisan_ve_hesabi_yeniden_aktiflesir()
    {
        var danisan = TestVerisi.Danisan(TestVerisi.Diyetisyen());
        var hesap = new User("danisan.b@ornek.test", UserRole.Client);

        danisan.Deactivate();
        hesap.Deactivate();
        Assert.False(danisan.IsActive);
        Assert.False(hesap.IsActive);

        danisan.Activate();
        hesap.Activate();
        Assert.True(danisan.IsActive);
        Assert.True(hesap.IsActive);
    }

    [Fact]
    public void Kisit_listesi_verilen_listeyle_degisir()
    {
        var danisan = TestVerisi.Danisan(TestVerisi.Diyetisyen());
        Guid yumurta = Guid.NewGuid(), peynir = Guid.NewGuid(), fistik = Guid.NewGuid();

        danisan.SetRestrictions([new FoodRestriction(yumurta, RestrictionType.Allergy), new FoodRestriction(peynir, RestrictionType.Dislike)]);
        var ilkYumurtaKaydi = danisan.Restrictions.Single(r => r.FoodItemId == yumurta);

        danisan.SetRestrictions([new FoodRestriction(yumurta, RestrictionType.Dislike), new FoodRestriction(fistik, RestrictionType.Allergy)]);

        Assert.Equal(2, danisan.Restrictions.Count);
        Assert.Equal(RestrictionType.Dislike, danisan.GetRestriction(yumurta));
        Assert.Null(danisan.GetRestriction(peynir));
        Assert.Equal(RestrictionType.Allergy, danisan.GetRestriction(fistik));

        // Listede kalan besinin kaydı aynı nesne, yalnızca türü değişti (veritabanında UPDATE)
        Assert.Same(ilkYumurtaKaydi, danisan.Restrictions.Single(r => r.FoodItemId == yumurta));
    }

    [Fact]
    public void Ayni_besin_kisit_listesine_iki_kez_eklenemez()
    {
        var danisan = TestVerisi.Danisan(TestVerisi.Diyetisyen());
        var besin = Guid.NewGuid();

        Assert.Throws<DomainException>(() => danisan.SetRestrictions(
            [new FoodRestriction(besin, RestrictionType.Allergy), new FoodRestriction(besin, RestrictionType.Dislike)]));
        Assert.Empty(danisan.Restrictions);
    }

    [Fact]
    public void Denetim_kaydinin_ayrintisi_temizlenir_islem_bilgisi_kalir()
    {
        var kayit = new AuditLog(Guid.NewGuid(), "ClientUpdated", "Client", Guid.NewGuid(),
            """{"targetWeightKg":{"old":"65","new":"62"}}""", null);

        kayit.ClearDetails();

        Assert.Null(kayit.Details);
        Assert.Equal("ClientUpdated", kayit.Action);
        Assert.Equal("Client", kayit.EntityType);
    }

    [Fact]
    public void Olcum_sinirlarin_disinda_girilemez()
    {
        var gun = new DateOnly(2026, 12, 1);

        var olcum = new Measurement(Guid.NewGuid(), gun, 70.4m, 168m, 82m, null, null, null);

        Assert.Equal(70.4m, olcum.WeightKg);
        Assert.Throws<DomainException>(() => new Measurement(Guid.NewGuid(), gun, 400m, 168m, 82m, null, null, null));
        Assert.Throws<DomainException>(() => new Measurement(Guid.NewGuid(), gun, 70m, 168m, 82m, null, 90m, null));
    }

    [Fact]
    public void Olcum_duzeltilir_hatali_degerde_hic_degismez()
    {
        var olcum = new Measurement(Guid.NewGuid(), new DateOnly(2026, 12, 1), 70.4m, 168m, 82m, null, null, null);
        var duzeltilenGun = new DateOnly(2026, 11, 30);

        olcum.Update(duzeltilenGun, 70.2m, 168m, 81.5m, 98m, 28m, "Sabah aç karnına");

        Assert.Equal(duzeltilenGun, olcum.MeasuredOn);
        Assert.Equal(70.2m, olcum.WeightKg);
        Assert.Equal(81.5m, olcum.WaistCm);
        Assert.Equal(98m, olcum.HipCm);
        Assert.Equal(28m, olcum.BodyFatPercent);
        Assert.Equal("Sabah aç karnına", olcum.Note);

        // Bel çevresi sınır dışı: tarih ve kilo da eski hâlinde kalır
        Assert.Throws<DomainException>(() => olcum.Update(new DateOnly(2026, 12, 2), 69m, 168m, 10m, null, null, null));
        Assert.Equal(duzeltilenGun, olcum.MeasuredOn);
        Assert.Equal(70.2m, olcum.WeightKg);
    }

    [Fact]
    public void Fotograf_yalnizca_JPEG_PNG_ve_en_fazla_5_MB()
    {
        Assert.Equal(PhotoInfo.MaxSizeBytes, PhotoInfo.Create("a.jpg", "image/jpeg", 5 * 1024 * 1024).SizeBytes);
        Assert.Throws<DomainException>(() => PhotoInfo.Create("a.gif", "image/gif", 1000));
        Assert.Throws<DomainException>(() => PhotoInfo.Create("b.png", "image/png", 5 * 1024 * 1024 + 1));
        Assert.Throws<DomainException>(() => PhotoInfo.Create("c.png", "image/png", 0));
    }

    [Fact]
    public void Ogun_kaydina_tek_fotograf_eklenir()
    {
        var kayit = new MealLog(Guid.NewGuid(), Guid.NewGuid(), new DateOnly(2026, 12, 1), MealLogStatus.Partial, "Yarısını yedim");

        kayit.AttachPhoto(PhotoInfo.Create("meal-photos/1.jpg", "image/jpeg", 1000));

        Assert.NotNull(kayit.Photo);
        Assert.Throws<DomainException>(() => kayit.AttachPhoto(PhotoInfo.Create("meal-photos/2.jpg", "image/jpeg", 1000)));
    }

    [Fact]
    public void Plan_disi_yemek_adi_kirpilir_enerji_ve_not_istege_baglidir()
    {
        var yemek = new ExtraMeal(Guid.NewGuid(), new DateOnly(2026, 12, 1), "  Simit ", null, "  ");

        Assert.Equal("Simit", yemek.Name);
        Assert.Null(yemek.EnergyKcal);
        Assert.Null(yemek.Note);
    }

    [Theory]
    [InlineData("", 100)]
    [InlineData("   ", 100)]
    [InlineData("Simit", -1)]
    [InlineData("Simit", 5001)]
    public void Plan_disi_yemekte_bos_ad_ve_sinir_disi_enerji_reddedilir(string ad, int kcal) =>
        Assert.Throws<DomainException>(() => new ExtraMeal(Guid.NewGuid(), new DateOnly(2026, 12, 1), ad, kcal, null));
}
