package com.devmozip.backend.config;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;

import static org.assertj.core.api.Assertions.assertThat;

class MessengerRealtimePropertiesTest {
	@ParameterizedTest
	@ValueSource(strings = {"https://site.test", "https://site.test/", "https://site.test/devmozip", " https://site.test/devmozip/ "})
	void 하위_경로가_있는_서비스_주소에서도_Origin만_비교한다(String address) {
		MessengerRealtimeProperties properties = properties(address);
		assertThat(properties.normalizedOrigin()).isEqualTo("https://site.test");
		assertThat(properties.allowsOrigin("https://site.test")).isTrue();
		assertThat(properties.allowsOrigin("https://site.test/devmozip")).isFalse();
		assertThat(properties.allowsOrigin("https://site.test.evil.test")).isFalse();
		assertThat(properties.allowsOrigin("http://site.test")).isFalse();
		assertThat(properties.allowsOrigin(null)).isFalse();
	}

	@Test void 포트를_유지한다() {
		assertThat(properties("http://localhost:3000/devmozip").normalizedOrigin()).isEqualTo("http://localhost:3000");
	}

	@Test void 값이_없으면_모두_거부한다() {
		assertThat(properties(" ").normalizedOrigin()).isNull();
		assertThat(properties("").allowsOrigin("https://site.test")).isFalse();
	}

	private static MessengerRealtimeProperties properties(String address) {
		MessengerRealtimeProperties properties = new MessengerRealtimeProperties();
		properties.setAllowedOrigin(address);
		return properties;
	}
}
