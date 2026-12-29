package org.finki.puru.advinfo.securewebapp.config;

import org.apache.coyote.http11.AbstractHttp11Protocol;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.tomcat.servlet.TomcatServletWebServerFactory;
import org.springframework.boot.web.server.WebServerFactoryCustomizer;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

@Configuration
public class PostQuantumTlsConfig {
    @Bean
    WebServerFactoryCustomizer<TomcatServletWebServerFactory> pqGroups(@Value("${tls.cipher-group}") String cipherGroup) {
        return factory -> factory.addConnectorCustomizers(connector -> {
            if (connector.getProtocolHandler() instanceof AbstractHttp11Protocol<?> http) {
                for (var host : http.findSslHostConfigs()) {
                    host.setGroups(cipherGroup);
                }
            }
        });
    }

}
