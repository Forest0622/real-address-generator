.PHONY: build run alias clean

build:
	./scripts/build.sh

run: build
	open "dist/真实地址生成器.app"

alias: build
	./scripts/install-devhub.sh

clean:
	rm -rf build dist
