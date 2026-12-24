# MIS 420 - Motor Insurance Policy Lapse (Retention)
# 02: Betimsel analiz ve segmentlere gore churn.
# Girdi: clean.csv (01'den). Cikti: 2 betimsel tablo (CSV) + churn grafikleri (PNG).
# Ek paket gerekmez (base R). Tum tablo/grafik metinleri Ingilizce.

df <- read.csv("data/processed/clean.csv", stringsAsFactors = FALSE)
df$Date_next_renewal <- as.Date(df$Date_next_renewal)

cat("Satir:", nrow(df), "| Genel churn orani: %",
    round(100 * mean(df$churn), 1), "\n", sep = "")

# ============================================================
# 1) BETIMSEL TABLO - SAYISAL DEGISKENLER
# ============================================================
# Not: N_claims_history ve R_Claims_history sizinti suphesi nedeniyle
# modele girmeyecek, bu yuzden betimsel tabloya da almiyoruz.
sayisal <- c("Premium", "Seniority", "Policies_in_force",
             "driver_age", "licence_years", "vehicle_age", "Power")

ozet_sayisal <- data.frame(
  Variable = sayisal,
  N        = sapply(sayisal, function(s) sum(!is.na(df[[s]]))),
  Mean     = sapply(sayisal, function(s) round(mean(df[[s]], na.rm = TRUE), 1)),
  SD       = sapply(sayisal, function(s) round(sd(df[[s]],   na.rm = TRUE), 1)),
  Min      = sapply(sayisal, function(s) round(min(df[[s]],  na.rm = TRUE), 1)),
  Median   = sapply(sayisal, function(s) round(median(df[[s]], na.rm = TRUE), 1)),
  Max      = sapply(sayisal, function(s) round(max(df[[s]],  na.rm = TRUE), 1)),
  row.names = NULL
)
cat("\n--- Descriptive statistics: numeric variables ---\n")
print(ozet_sayisal)
write.csv(ozet_sayisal, "outputs/tables/descriptive_numeric.csv", row.names = FALSE)

# ============================================================
# 2) BETIMSEL TABLO - KATEGORIK DEGISKENLER (+ churn orani)
# ============================================================
kategorik <- c("channel", "payment", "area", "vehicle_type",
               "second_driver", "fuel")

# Her kategori icin: sayi, yuzde pay ve churn orani.
satirlar <- list()
for (s in kategorik) {
  sayi   <- table(df[[s]])
  pay    <- round(100 * sayi / nrow(df), 1)
  churn  <- round(100 * tapply(df$churn, df[[s]], mean), 1)
  satirlar[[s]] <- data.frame(
    Variable   = s,
    Level      = names(sayi),
    N          = as.integer(sayi),
    Share_pct  = as.numeric(pay),
    Churn_pct  = as.numeric(churn[names(sayi)]),
    row.names  = NULL
  )
}
ozet_kategorik <- do.call(rbind, satirlar)
cat("\n--- Churn rate by category ---\n")
print(ozet_kategorik, row.names = FALSE)
write.csv(ozet_kategorik, "outputs/tables/descriptive_categorical.csv", row.names = FALSE)

# ============================================================
# 3) CHURN GRAFIKLERI (kanal, bolge, arac, odeme)
# ============================================================
# Yardimci: bir kategorik degiskene gore churn barplot'u cizer,
# cubuklarin ustune yuzde degerini yazar. Basliklar Ingilizce.
genel <- 100 * mean(df$churn)

churn_bar <- function(degisken, baslik) {
  oran <- sort(100 * tapply(df$churn, df[[degisken]], mean), decreasing = TRUE)
  bp <- barplot(oran, col = "#4C72B0", border = NA,
                ylim = c(0, max(oran) * 1.2),
                ylab = "Churn rate (%)", main = baslik,
                cex.names = 0.9)
  text(bp, oran + max(oran) * 0.05, labels = paste0(round(oran, 1), "%"), cex = 0.9)
  abline(h = genel, lty = 2, col = "grey40")        # genel ortalama cizgisi
}

# 2x2 panelde dort grafik tek PNG.
png("outputs/figures/churn_by_segment.png", width = 1000, height = 800, res = 110)
par(mfrow = c(2, 2), mar = c(4, 4, 3, 1))
churn_bar("channel",      "Churn by distribution channel")
churn_bar("payment",      "Churn by payment frequency")
churn_bar("area",         "Churn by area")
churn_bar("vehicle_type", "Churn by vehicle type")
# Ortak alt not: kesikli gri cizgi genel churn ortalamasidir.
mtext(paste0("Dashed line = overall churn rate (", round(genel, 1), "%)"),
      side = 1, outer = TRUE, line = -1.2, cex = 0.8, col = "grey40")
dev.off()
cat("\nchurn_by_segment.png yazildi (2x2 panel).\n")
