# MIS 420 - Motor Insurance Policy Lapse (Retention)
# 03: Lojistik regresyon + karar agaci, zaman bazli train/test, AUC karsilastirmasi.
# Girdi: clean.csv. Cikti: scores.csv (test seti skorlari) + ROC/tree PNG'leri.
# Konsola basilan tum metinler Ingilizce. Karar agaci icin rpart (R ile gelir).

library(rpart)
set.seed(420)   # agacin tekrarlanabilir olmasi icin

df <- read.csv("data/processed/clean.csv", stringsAsFactors = FALSE)
df$Date_next_renewal <- as.Date(df$Date_next_renewal)

# ============================================================
# 1) ONAYLANAN DUZELTMELER (yalnizca modele giren veride)
# ============================================================
# licence_years negatifleri (ehliyet tarihi > yenileme tarihi) 0'a cekilir.
neg_lic <- sum(df$licence_years < 0, na.rm = TRUE)
df$licence_years[df$licence_years < 0] <- 0

# Power = 0 olan satirlar (hatali/eksik guc) tamamen dislanir.
pow0 <- sum(df$Power == 0, na.rm = TRUE)
df <- df[df$Power > 0, ]

cat("Corrections -> licence_years set to 0:", neg_lic,
    "| rows dropped (Power=0):", pow0, "\n")
cat("Rows used for modelling:", nrow(df), "\n")

# ============================================================
# 2) MODELE GIRECEK DEGISKENLER
# ============================================================
# DISLANANLAR (sizinti / kimlik / hedef / ayirma):
#  - Lapse, Date_lapse, N_claims_year, Cost_claims_year, Value_vehicle: sonuc/gelecek
#  - N_claims_history, R_Claims_history: yildan yila sabit -> gelecegi iceriyor (onaylandi)
#  - churn_yenileme: yalnizca saglama; ID, Date_next_renewal: kimlik/ayirma
#  - renewal_year: zaman ayirma icin kullanilir, prediktor degil
faktorler <- c("channel", "payment", "area", "vehicle_type", "second_driver", "fuel")
for (s in faktorler) df[[s]] <- factor(df[[s]])

prediktorler <- c("Seniority", "Policies_in_force", "channel", "payment",
                  "Premium", "vehicle_type", "area", "driver_age",
                  "licence_years", "second_driver", "vehicle_age", "Power", "fuel")
formul <- as.formula(paste("churn ~", paste(prediktorler, collapse = " + ")))

# ============================================================
# 3) ZAMAN BAZLI TRAIN / TEST AYRIMI
# ============================================================
# Train: 2016-2017 yenilemeleri | Test: 2018 yenilemeleri (ileriye donuk test).
train <- df[df$renewal_year %in% c(2016, 2017), ]
test  <- df[df$renewal_year == 2018, ]
cat("\nTrain rows (2016-2017):", nrow(train),
    "| churn:", round(100 * mean(train$churn), 1), "%\n")
cat("Test rows (2018):", nrow(test),
    "| churn:", round(100 * mean(test$churn), 1), "%\n")

# ============================================================
# 4) MODELLER
# ============================================================
# (a) Lojistik regresyon
logit <- glm(formul, data = train, family = binomial)

# (b) Karar agaci (cp kucuk tutuldu; asiri buyumeyi cp ile sinirliyoruz)
tree <- rpart(formul, data = train, method = "class",
              control = rpart.control(cp = 0.001, minbucket = 200))

# Test setinde churn olasiliklari
p_logit <- predict(logit, newdata = test, type = "response")
p_tree  <- predict(tree,  newdata = test, type = "prob")[, "1"]

# ============================================================
# 5) AUC (base R, Mann-Whitney siralamasiyla; ek paket gerekmez)
# ============================================================
auc <- function(skor, gercek) {
  n1 <- sum(gercek == 1); n0 <- sum(gercek == 0)
  r  <- rank(skor)
  (sum(r[gercek == 1]) - n1 * (n1 + 1) / 2) / (n1 * n0)
}
auc_logit <- auc(p_logit, test$churn)
auc_tree  <- auc(p_tree,  test$churn)
cat("\n--- Test AUC (2018) ---\n")
cat("Logistic regression:", round(auc_logit, 3), "\n")
cat("Decision tree       :", round(auc_tree, 3), "\n")
kazanan <- if (auc_logit >= auc_tree) "Logistic regression" else "Decision tree"
cat("Selected model:", kazanan, "\n")

# ============================================================
# 6) ROC EGRILERI (Ingilizce etiketli)
# ============================================================
roc_noktalari <- function(skor, gercek) {
  es <- order(skor, decreasing = TRUE)
  g  <- gercek[es]
  tpr <- cumsum(g) / sum(g)
  fpr <- cumsum(1 - g) / sum(1 - g)
  list(fpr = c(0, fpr), tpr = c(0, tpr))
}
rl <- roc_noktalari(p_logit, test$churn)
rt <- roc_noktalari(p_tree,  test$churn)

png("outputs/figures/roc_curves.png", width = 700, height = 700, res = 110)
plot(rl$fpr, rl$tpr, type = "l", lwd = 2, col = "#4C72B0",
     xlab = "False positive rate", ylab = "True positive rate",
     main = "ROC curves on 2018 test set")
lines(rt$fpr, rt$tpr, lwd = 2, col = "#C44E52")
abline(0, 1, lty = 2, col = "grey60")
legend("bottomright", bty = "n",
       legend = c(paste0("Logistic (AUC ", round(auc_logit, 3), ")"),
                  paste0("Decision tree (AUC ", round(auc_tree, 3), ")")),
       col = c("#4C72B0", "#C44E52"), lwd = 2)
dev.off()
cat("\nroc_curves.png written.\n")

# Karar agaci gorseli (base plot; rpart.plot gerekmez)
png("outputs/figures/decision_tree.png", width = 900, height = 700, res = 110)
par(mar = c(1, 1, 2, 1))
plot(tree, uniform = TRUE, margin = 0.1, main = "Decision tree (training data)")
text(tree, use.n = TRUE, cex = 0.7)
dev.off()
cat("decision_tree.png written.\n")

# ============================================================
# 7) SKORLARI KAYDET (test seti) -> scores.csv
# ============================================================
# Asama 4 (hedefleme) bu dosyayi kullanacak. Her iki model skoru da yazilir.
scores <- data.frame(
  ID                = test$ID,
  Date_next_renewal = test$Date_next_renewal,
  renewal_year      = test$renewal_year,
  churn             = test$churn,
  p_logit           = round(p_logit, 4),
  p_tree            = round(p_tree, 4),
  row.names         = NULL
)
write.csv(scores, "data/processed/scores.csv", row.names = FALSE)
cat("scores.csv written:", nrow(scores), "rows (2018 test set).\n")
