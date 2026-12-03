function togglePip() {
  if (document.pictureInPictureElement) {
    document.exitPictureInPicture();
    return;
  }
  const videos = [...document.querySelectorAll("video")].filter(
    (v) => v.readyState > 0 && !v.disablePictureInPicture
  );
  if (!videos.length) return;
  const area = (v) => v.getBoundingClientRect().width * v.getBoundingClientRect().height;
  const video = videos.find((v) => !v.paused) ?? videos.sort((a, b) => area(b) - area(a))[0];
  video.requestPictureInPicture().catch(() => {});
}

chrome.action.onClicked.addListener((tab) => {
  chrome.scripting.executeScript({
    target: { tabId: tab.id },
    func: togglePip,
  });
});
