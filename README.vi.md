<p align="center"><img src="docs/icon.png" width="128" alt="Biểu tượng Daylight: mặt trời mọc sau thanh Dock"></p>

<h1 align="center">Daylight</h1>

<p align="center">Sáu thế giới nhỏ cho máy Mac của bạn. Mỗi thế giới có màn hình riêng, Dock riêng, và những con vật sống trên đó.</p>

<p align="center"><a href="README.md">English</a> · <b>Tiếng Việt</b></p>

![Ridgeline: núi tuyết, rừng thông và hồ nước](docs/ridgeline.jpg)

Daylight tự vẽ Dock và màn hình chính thay cho bản có sẵn. App của bạn vẫn vậy, đúng thứ tự cũ. Xung
quanh chúng là một khung cảnh, một chiếc đồng hồ hòa vào cảnh, và một chú mèo hay ngủ trên app bạn dùng.

## Các theme

| | |
|---|---|
| ![Windowlight](docs/windowlight.jpg) **Windowlight**: góc phòng nắng có cây và sách. Mèo đi dạo trên các app, rửa mặt, ngủ và khều icon bên cạnh. | ![Shallows](docs/shallows.jpg) **Shallows**: hàng dừa và nước trong, giờ được viết trên cát. Cá bơi trong Dock, cá heo phóng qua các app. |
| ![Ridgeline](docs/ridgeline.jpg) **Ridgeline**: hồ nước dưới chân núi tuyết. Chim đậu lên app, icon nhô lên sau dãy núi khi bạn trỏ vào. | ![Citrus](docs/citrus.jpg) **Citrus**: cây cam trong nắng. Mỗi app là một lát trái cây, có ong ghé thăm. |
| ![Canopy](docs/canopy.jpg) **Canopy**: giữa rừng sâu. App mọc trên dây leo, có sóc ngồi gặm hạt. | ![Dune](docs/dune.jpg) **Dune**: ốc đảo lúc hoàng hôn. Cáo sa mạc chơi đùa trên app, đoàn lạc đà đi phía sau. |

## Tính năng

- **Dock riêng.** Mở, ẩn, thoát app; kéo thả file vào app, thư mục hoặc Thùng rác. Tự nhường chỗ khi có
  app full screen, và có thể ẩn cho tới khi bạn trỏ vào.
- **App nằm trong cảnh.** Đặt tối đa sáu app ngay trên màn hình chính.
- **Icon theo ý bạn.** Màu đặc, kính trong, hoặc giữ nguyên bản gốc.
- **Tự phối.** Ghép Dock bất kỳ với cảnh bất kỳ, hoặc ảnh của bạn, rồi lưu thành theme riêng.
- **Sáu chú mèo.** Tam thể, Xiêm, trắng, vàng, xám xanh hoặc đen trắng.
- **Luôn quay lại được.** *Restore Original Look* trả lại Dock, hình nền và giao diện như trước.

![Cửa sổ Daylight: theme ở bên trái, thiết lập ở bên phải](docs/window.jpg)

## Cài đặt

Cần macOS 26 trở lên.

1. Tải `Daylight.dmg` ở trang Releases, mở ra và kéo Daylight vào Applications.
2. Mở Daylight. App chưa được Apple công chứng nên lần đầu macOS sẽ chặn. Vào
   **System Settings > Privacy & Security**, kéo xuống và bấm **Open Anyway**.
3. Chọn theme rồi bấm **Apply**. macOS sẽ hỏi quyền điều khiển System Events. Daylight cần quyền này để
   dời Dock của macOS sang bên và đổi giao diện sáng, tối.

### Dùng hằng ngày

| Bạn muốn | Cách làm |
|---|---|
| Đóng cửa sổ, giữ Dock | <kbd>⌘Q</kbd>, <kbd>⌘W</kbd> hoặc nút đỏ |
| Mở lại cửa sổ | Biểu tượng mặt trời trên thanh menu > **Open Daylight** |
| Tự mở cùng máy | Biểu tượng mặt trời > **Open with macOS** |
| Lấy lại Dock của macOS | Biểu tượng mặt trời > **Quit Daylight** |
| Hoàn tác tất cả | Biểu tượng mặt trời > **Restore Original Look** |

Dock của macOS không bao giờ mất. Khi dùng theme, nó ẩn ở cạnh trái của màn hình chính.

### Gỡ cài đặt

Chọn **Restore Original Look** trước, sau đó thoát Daylight và bỏ app vào Thùng rác. Dữ liệu của app nằm ở
`~/Library/Application Support/Daylight`.

## Nên biết

- Dock này chưa hiện số thông báo, cửa sổ đã thu nhỏ, hay các lệnh riêng mà một số app thêm vào menu Dock.
- Dock không chừa chỗ, nên cửa sổ phóng to có thể nằm phía sau nó. Bật **Hide until pointed at** nếu thấy vướng.
- Icon theo đúng thứ tự Dock của macOS. Muốn sắp xếp lại thì sắp xếp ở đó.
- macOS giữ hình nền riêng cho từng Space và chỉ cho app đổi Space đang hiện. Các Space khác sẽ đổi, hoặc
  trở về như cũ, khi bạn ghé qua lần đầu lúc Daylight đang mở.
- Các con vật nghỉ khi máy bật Low Power Mode hoặc Reduce Motion.

## Riêng tư

Daylight không kết nối internet và không thu thập gì. Mọi thứ app ghi nhớ đều nằm trên máy của bạn.

## Tự build

Cần Xcode 26.

```sh
./install.sh    # build, chạy test và cài app vào Applications
./package.sh    # tạo dist/Daylight.dmg cho cả Apple silicon và Intel
```

Hoặc mở `Daylight.xcodeproj` rồi bấm Run. Cấu trúc mã nguồn có trong [README tiếng Anh](README.md#how-it-is-put-together).

Mọi thứ bạn thấy đều được tạo bằng mã, từ phong cảnh đến các chú mèo. Không dùng mô hình 3D, ảnh có sẵn hay
thư viện ngoài.
