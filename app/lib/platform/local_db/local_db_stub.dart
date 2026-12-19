/// 웹이 아닌 플랫폼: 로컬 저장은 늘 영속이다. drift 의 웹 결과 처리기가 없다.
void Function(Object?)? webStorageResultHandler(void Function() onInMemory) =>
    null;
