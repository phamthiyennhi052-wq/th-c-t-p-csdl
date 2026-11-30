// Ghi nhật ký hoạt động phía client: gom sự kiện trong bộ nhớ, gửi lên SQL Server theo lô (TVP dbo.KieuNhatKy).
// - Gọi NhatKy.Ghi(...) ở bất kỳ đâu: chỉ đưa vào hàng đợi, không chặn giao diện, không mở kết nối.
// - Gửi lô khi đủ 100 dòng hoặc sau 5 giây; khi đăng xuất / đóng ứng dụng gọi NhatKy.GuiNgay().
// - Danh mục hành động đọc từ LoaiHanhDong (CoGhi = 1): hành động đang tắt không gửi lên, không fix cứng trong code.
// - Lỗi ghi nhật ký không làm hỏng thao tác nghiệp vụ của người dùng.
using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.Data;
using System.Threading;
using System.Threading.Tasks;
using Microsoft.Data.SqlClient;

public static class NhatKy
{
    private static string _chuoiKetNoi;
    private static readonly ConcurrentQueue<object[]> _hangDoi = new ConcurrentQueue<object[]>();
    private static HashSet<string> _maHDDuocGhi = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
    private static Timer _hen;
    private static readonly SemaphoreSlim _khoa = new SemaphoreSlim(1, 1);
    private const int KichThuocLo = 100, ChuKyGiay = 5, ToiDaHangDoi = 20000;

    // Thông tin phiên hiện tại (gán sau khi đăng nhập thành công)
    public static string MaCB { get; private set; }
    public static Guid? MaPhien { get; private set; }
    public static string DiaChiIP { get; set; }

    public static void KhoiTao(string chuoiKetNoi)
    {
        _chuoiKetNoi = chuoiKetNoi;
        TaiDanhMuc();
        _hen = new Timer(state => _ = GuiAsync(), null, ChuKyGiay * 1000, ChuKyGiay * 1000);
    }

    // Đọc lại khi quản trị bật/tắt hành động trong danh mục
    public static void TaiDanhMuc()
    {
        var ds = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        using var cn = new SqlConnection(_chuoiKetNoi);
        using var cmd = new SqlCommand("SELECT MaHD FROM dbo.LoaiHanhDong WHERE CoGhi = 1", cn);
        cn.Open();
        using var rd = cmd.ExecuteReader();
        while (rd.Read()) ds.Add(rd.GetString(0));
        _maHDDuocGhi = ds;
    }

    public static void BatDauPhien(string maCB) { MaCB = maCB; MaPhien = Guid.NewGuid(); }
    public static void KetThucPhien() { GuiNgay(); MaCB = null; MaPhien = null; }

    // Ghi một sự kiện. maHD là mã trong LoaiHanhDong, ví dụ "GUI", "TAO", "XEM", "DANG_XUAT".
    public static void Ghi(string maHD, string doiTuong = null, object maDoiTuong = null,
                           string noiDung = null, bool ketQua = true, string maCB = null)
    {
        if (!_maHDDuocGhi.Contains(maHD) || _hangDoi.Count >= ToiDaHangDoi) return;
        _hangDoi.Enqueue(new object[] {
            DateTime.Now, (object)(maCB ?? MaCB) ?? DBNull.Value, maHD, ketQua,
            (object)doiTuong ?? DBNull.Value, (object)maDoiTuong?.ToString() ?? DBNull.Value,
            (object)Cat(noiDung, 1000) ?? DBNull.Value, (object)MaPhien ?? DBNull.Value,
            (object)DiaChiIP ?? DBNull.Value });
        if (_hangDoi.Count >= KichThuocLo) _ = GuiAsync();
    }

    public static void GuiNgay() => GuiAsync(cho: true).GetAwaiter().GetResult();

    private static async Task GuiAsync(bool cho = false)
    {
        if (_hangDoi.IsEmpty && !cho) return;
        if (cho) await _khoa.WaitAsync().ConfigureAwait(false);
        else if (!await _khoa.WaitAsync(0).ConfigureAwait(false)) return;
        var lo = new List<object[]>();
        try
        {
            while (_hangDoi.TryDequeue(out var dong))
            {
                lo.Add(dong);
                if (lo.Count == 1000) { await GuiLoAsync(lo).ConfigureAwait(false); lo.Clear(); }
            }
            if (lo.Count > 0) await GuiLoAsync(lo).ConfigureAwait(false);
        }
        catch
        {
            foreach (var d in lo) _hangDoi.Enqueue(d);   // máy chủ tạm lỗi: giữ lại, lần sau gửi tiếp
        }
        finally { _khoa.Release(); }
    }

    private static async Task GuiLoAsync(List<object[]> lo)
    {
        var bang = new DataTable();
        bang.Columns.Add("ThoiGian", typeof(DateTime));
        bang.Columns.Add("MaCB", typeof(string));
        bang.Columns.Add("MaHD", typeof(string));
        bang.Columns.Add("KetQua", typeof(bool));
        bang.Columns.Add("DoiTuong", typeof(string));
        bang.Columns.Add("MaDoiTuong", typeof(string));
        bang.Columns.Add("NoiDung", typeof(string));
        bang.Columns.Add("MaPhien", typeof(Guid));
        bang.Columns.Add("DiaChiIP", typeof(string));
        foreach (var d in lo) bang.Rows.Add(d);

        using var cn = new SqlConnection(_chuoiKetNoi);
        using var cmd = new SqlCommand("dbo.sp_GhiNhatKyLo", cn) { CommandType = CommandType.StoredProcedure };
        var p = cmd.Parameters.AddWithValue("@DanhSach", bang);
        p.SqlDbType = SqlDbType.Structured;
        p.TypeName = "dbo.KieuNhatKy";
        await cn.OpenAsync().ConfigureAwait(false);
        await cmd.ExecuteNonQueryAsync().ConfigureAwait(false);
    }

    private static string Cat(string s, int n) => s == null || s.Length <= n ? s : s.Substring(0, n);
}

/* ===================== Ví dụ dùng =====================
// Khởi động ứng dụng
NhatKy.KhoiTao(chuoiKetNoi);
NhatKy.DiaChiIP = "10.10.1.21";

// Đăng nhập
try {
    var cb = DangNhap(tenDangNhap, matKhau);          // gọi dbo.sp_DangNhap
    NhatKy.BatDauPhien(cb.MaCB);
    NhatKy.Ghi("DANG_NHAP");
} catch (SqlException ex) {
    NhatKy.Ghi("DANG_NHAP_LOI", noiDung: $"{tenDangNhap} | {ex.Number}", ketQua: false);
    NhatKy.GuiNgay();                                  // sự kiện an ninh: gửi ngay
}

// Lập hồ sơ, gửi hồ sơ, xử lý...
NhatKy.Ghi("TAO",  "HoSoCongViec", maHS, tenHS);
NhatKy.Ghi("GUI",  "HoSoCongViec", maHS, kyHieuHS);
NhatKy.Ghi("GIAO", "NguoiNhanHoSo", maNN, $"Giao cho {maCBXuLy}");
NhatKy.Ghi("XUAT_DU_LIEU", "HoSoCongViec", null, "Hồ sơ đến tháng 11 (Excel)");

// Thao tác nghiệp vụ bị máy chủ từ chối: vẫn ghi, KetQua = false
catch (SqlException ex) { NhatKy.Ghi("GUI", "HoSoCongViec", maHS, ex.Message, ketQua: false); }

// Đăng xuất / đóng ứng dụng
NhatKy.Ghi("DANG_XUAT");
NhatKy.KetThucPhien();                                 // gửi nốt hàng đợi
======================================================= */
