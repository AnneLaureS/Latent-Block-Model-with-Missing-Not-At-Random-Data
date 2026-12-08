// Kernel for the missing cells of the LBM-MNAR variational criterion
// (Frisch, Leger & Grandvalet 2022, Appendix A).
//
// For a missing cell (i, j) and block (k, l), with
//   u = mu + nuA_i + nuC_j,  y = nuB_i + nuD_j,
//   VX = rhoA_i + rhoC_j,    VY = rhoB_i + rhoD_j,  p = pi_kl,
//   f(u, y, p) = log(1 - p expit(u + y) - (1 - p) expit(u - y)),
// the second-order Taylor approximation of E_q[f] is
//   h = f + (f_uu VX + f_yy VY) / 2.
// The kernel returns sum_{ij missing} sum_kl tau_ik nu_jl h and, on demand,
// its derivatives with respect to the row/column variational parameters, the
// class responsibilities and pi.

#include <Rcpp.h>
#include <cmath>
#include <vector>
#ifdef _OPENMP
#include <omp.h>
#endif
// [[Rcpp::plugins(openmp)]]

using namespace Rcpp;

static inline double expit(double t) { return 1.0 / (1.0 + std::exp(-t)); }

// [[Rcpp::export]]
List mnar_missing_kernel(IntegerVector row_ptr, IntegerVector col_idx,
                         NumericVector uA, NumericVector uC,   // mu+nuA_i, nuC_j
                         NumericVector yB, NumericVector yD,   // nuB_i, nuD_j
                         NumericVector vA, NumericVector vC,   // rhoA_i, rhoC_j
                         NumericVector vB, NumericVector vD,   // rhoB_i, rhoD_j
                         NumericMatrix pi, NumericMatrix tau, NumericMatrix nu,
                         bool grad_cont, bool grad_pi, bool s_tau, bool s_nu,
                         int threads) {
  const int n1 = tau.nrow(), n2 = nu.nrow(), K = tau.ncol(), L = nu.ncol();
  const double *pUA = uA.begin(), *pUC = uC.begin(), *pYB = yB.begin(), *pYD = yD.begin();
  const double *pVA = vA.begin(), *pVC = vC.begin(), *pVB = vB.begin(), *pVD = vD.begin();
  const double *pPi = pi.begin(), *pTau = tau.begin(), *pNu = nu.begin();
  const int *rp = row_ptr.begin(), *ci = col_idx.begin();

  NumericVector gA(n1), gB(n1), gRA(n1), gRB(n1);           // row gradients
  NumericVector gC(n2), gD(n2), gRC(n2), gRD(n2);           // column gradients
  NumericMatrix Stau(n1, K), Snu(n2, L), Gpi(K, L);
  double *pgA = gA.begin(), *pgB = gB.begin(), *pgRA = gRA.begin(), *pgRB = gRB.begin();
  double *pStau = Stau.begin();
  double value = 0.0;

  std::vector<double> col_acc_global(4 * n2, 0.0), snu_global(s_nu ? n2 * L : 0, 0.0),
      gpi_global(K * L, 0.0);

#ifdef _OPENMP
  if (threads > 0) omp_set_num_threads(threads);
#endif

#pragma omp parallel
  {
    std::vector<double> col_acc(4 * n2, 0.0), snu_loc(s_nu ? n2 * L : 0, 0.0),
        gpi_loc(K * L, 0.0);
    double val_loc = 0.0;

#pragma omp for schedule(dynamic, 8)
    for (int i = 0; i < n1; ++i) {
      double ri_gu = 0, ri_gy = 0, ri_vx = 0, ri_vy = 0;
      for (int c = rp[i]; c < rp[i + 1]; ++c) {
        const int j = ci[c];
        const double u = pUA[i] + pUC[j], y = pYB[i] + pYD[j];
        const double VX = pVA[i] + pVC[j], VY = pVB[i] + pVD[j];
        // derivatives of a = expit(u + y) and b = expit(u - y) in their argument
        const double a = expit(u + y), b = expit(u - y);
        const double a1 = a * (1 - a), b1 = b * (1 - b);
        const double a2 = a1 * (1 - 2 * a), b2 = b1 * (1 - 2 * b);
        const double a3 = a1 * (1 - 6 * a + 6 * a * a), b3 = b1 * (1 - 6 * b + 6 * b * b);

        double c_gu = 0, c_gy = 0, c_vx = 0, c_vy = 0;
        for (int l = 0; l < L; ++l) {
          const double nu_jl = pNu[j + l * n2];
          for (int k = 0; k < K; ++k) {
            const double p = pPi[k + l * K], q = 1 - p;
            const double tau_ik = pTau[i + k * n1];
            const double w = tau_ik * nu_jl;
            // g = 1 - p a - q b and its partial derivatives
            const double g = 1 - p * a - q * b;
            const double ig = 1.0 / g;
            const double g_u = -p * a1 - q * b1, g_y = -p * a1 + q * b1;
            const double g_uu = -p * a2 - q * b2;          // = g_yy
            const double g_uy = -p * a2 + q * b2;
            const double fu = g_u * ig, fy = g_y * ig;
            const double guu = g_uu * ig, guy = g_uy * ig;
            const double f_uu = guu - fu * fu, f_yy = guu - fy * fy;
            const double h = std::log(g) + 0.5 * (f_uu * VX + f_yy * VY);

            val_loc += w * h;
            if (s_tau) pStau[i + k * n1] += nu_jl * h;
            if (s_nu) snu_loc[j + l * n2] += tau_ik * h;

            if (grad_cont || grad_pi) {
              if (grad_cont) {
                const double g_uuu = (-p * a3 - q * b3) * ig;   // = g_uyy
                const double g_uuy = (-p * a3 + q * b3) * ig;   // = g_yyy
                const double d_u_fuu = g_uuu - 3 * guu * fu + 2 * fu * fu * fu;
                const double d_u_fyy = g_uuu - guu * fu - 2 * fy * guy + 2 * fy * fy * fu;
                const double d_y_fuu = g_uuy - guu * fy - 2 * fu * guy + 2 * fu * fu * fy;
                const double d_y_fyy = g_uuy - 3 * guu * fy + 2 * fy * fy * fy;
                c_gu += w * (fu + 0.5 * (d_u_fuu * VX + d_u_fyy * VY));
                c_gy += w * (fy + 0.5 * (d_y_fuu * VX + d_y_fyy * VY));
                c_vx += w * 0.5 * f_uu;
                c_vy += w * 0.5 * f_yy;
              }
              if (grad_pi) {
                const double fp = (b - a) * ig;
                const double g_up = (b1 - a1) * ig, g_yp = -(a1 + b1) * ig;
                const double g_uup = (b2 - a2) * ig;           // = g_yyp
                const double d_p_fuu = g_uup - guu * fp - 2 * fu * g_up + 2 * fu * fu * fp;
                const double d_p_fyy = g_uup - guu * fp - 2 * fy * g_yp + 2 * fy * fy * fp;
                gpi_loc[k + l * K] += w * (fp + 0.5 * (d_p_fuu * VX + d_p_fyy * VY));
              }
            }
          }
        }
        if (grad_cont) {
          ri_gu += c_gu; ri_gy += c_gy; ri_vx += c_vx; ri_vy += c_vy;
          col_acc[j] += c_gu; col_acc[n2 + j] += c_gy;
          col_acc[2 * n2 + j] += c_vx; col_acc[3 * n2 + j] += c_vy;
        }
      }
      if (grad_cont) { pgA[i] = ri_gu; pgB[i] = ri_gy; pgRA[i] = ri_vx; pgRB[i] = ri_vy; }
    }

#pragma omp critical
    {
      value += val_loc;
      for (int t = 0; t < 4 * n2; ++t) col_acc_global[t] += col_acc[t];
      for (size_t t = 0; t < snu_loc.size(); ++t) snu_global[t] += snu_loc[t];
      for (int t = 0; t < K * L; ++t) gpi_global[t] += gpi_loc[t];
    }
  }

  for (int j = 0; j < n2; ++j) {
    gC[j] = col_acc_global[j]; gD[j] = col_acc_global[n2 + j];
    gRC[j] = col_acc_global[2 * n2 + j]; gRD[j] = col_acc_global[3 * n2 + j];
  }
  if (s_nu) std::copy(snu_global.begin(), snu_global.end(), Snu.begin());
  std::copy(gpi_global.begin(), gpi_global.end(), Gpi.begin());

  return List::create(_["value"] = value,
                      _["gA"] = gA, _["gB"] = gB, _["gRA"] = gRA, _["gRB"] = gRB,
                      _["gC"] = gC, _["gD"] = gD, _["gRC"] = gRC, _["gRD"] = gRD,
                      _["Stau"] = Stau, _["Snu"] = Snu, _["Gpi"] = Gpi);
}
